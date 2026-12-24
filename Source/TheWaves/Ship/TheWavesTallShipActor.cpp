#include "Ship/TheWavesTallShipActor.h"
#include "Components/BoxComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "Components/StaticMeshComponent.h"
#include "Simulation/TheWavesSimulationSubsystem.h"
#include "Simulation/TheWavesTsunamiMath.h"

namespace
{
	constexpr double ShipSampleLength = 18.0;
	constexpr double ShipSampleBeam = 5.6;
	constexpr double ShipMaxPitchRad = 0.235619; // 13.5 deg
	constexpr double ShipMaxRollRad = 0.087266;  // 5 deg
}

ATheWavesTallShipActor::ATheWavesTallShipActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PrePhysics;

	ShipRoot = CreateDefaultSubobject<USceneComponent>(TEXT("ShipRoot"));
	RootComponent = ShipRoot;

	HullMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("HullMesh"));
	HullMesh->SetupAttachment(ShipRoot);
	// Hull visuals are NoCollision so deck navigation is handled cleanly by WalkableDeckCollider + gunwale colliders
	HullMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	HullMesh->SetCollisionProfileName(TEXT("NoCollision"));

	WalkableDeckCollider = CreateDefaultSubobject<UBoxComponent>(TEXT("WalkableDeckCollider"));
	WalkableDeckCollider->SetupAttachment(ShipRoot);
	// 11 m beam x 36 m length x 0.4 m thick deck slab (in UE cm: half-extents 550 x 1800 x 20; top flush at Local Z = 0)
	WalkableDeckCollider->SetBoxExtent(FVector(550.0f, 1800.0f, 20.0f));
	WalkableDeckCollider->SetRelativeLocation(FVector(0.0f, 0.0f, -20.0f));
	WalkableDeckCollider->SetMobility(EComponentMobility::Movable);
	WalkableDeckCollider->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	WalkableDeckCollider->SetCollisionProfileName(TEXT("BlockAll"));
	WalkableDeckCollider->CanCharacterStepUpOn = ECB_Yes;
	WalkableDeckCollider->SetCanEverAffectNavigation(false);
}

void ATheWavesTallShipActor::BeginPlay()
{
	Super::BeginPlay();
	// Moor across the channel with the starboard rail facing the mouth.
	BaseYawRad=-1.29;
	BerthCenterMeters=FVector2D(-303.,-510.);
	BuildUpperRig();
	auto* Cube=LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Cube.Cube"));
	auto* Wood=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Materials/MI_OakShipPlanks.MI_OakShipPlanks"));
	auto Shelter=[&](FVector P,FVector Size){
		auto* Panel=NewObject<UStaticMeshComponent>(this);
		Panel->SetMobility(EComponentMobility::Movable);
		Panel->SetupAttachment(ShipRoot);
		Panel->SetStaticMesh(Cube);
		if(Wood) Panel->SetMaterial(0,Wood);
		Panel->SetRelativeLocation(P);
		Panel->SetRelativeScale3D(Size*.01);
		Panel->SetCollisionProfileName(TEXT("BlockAll"));
		Panel->RegisterComponent();
	};
	Shelter({0,698,254},{540,468,18});
	Shelter({0,915,124},{512,16,248});
	for(int Side:{-1,1})
	{
		Shelter({Side*246.,698,59},{16,420,118});
		Shelter({Side*246.,698,224},{16,420,48});
		Shelter({Side*246.,497,153},{16,19,104});
		Shelter({Side*165.,497,123},{160,16,246});
	}

	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->OnSimulationReset.AddDynamic(this, &ATheWavesTallShipActor::HandleSimulationReset);
	}

	SyncShipMotion(0.0f);
	LastFrameDeltaTransform = FTransform::Identity;
	LastFrameDeltaLocation = FVector::ZeroVector;
	LastFrameDeltaYawDeg = 0.0f;
	LastFrameOldTransform = GetActorTransform();
	LastFrameNewTransform = LastFrameOldTransform;
	bHasValidFrameDelta = false;
}

void ATheWavesTallShipActor::HandleSimulationReset()
{
	MooringOffsetMeters = FVector2D::ZeroVector;
	MooringVelocityMeters = FVector2D::ZeroVector;
	LastSampledSimTime = -1.0;
	SyncShipMotion(0.0f);
	LastFrameDeltaTransform = FTransform::Identity;
	LastFrameDeltaLocation = FVector::ZeroVector;
	LastFrameDeltaYawDeg = 0.0f;
	LastFrameOldTransform = GetActorTransform();
	LastFrameNewTransform = LastFrameOldTransform;
	bHasValidFrameDelta = false;
}

double ATheWavesTallShipActor::SampleDampedHeight(const FVector2D& SampleMeters, double Seconds) const
{
	const UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim)
	{
		return 0.0;
	}
	const double H0 = FTheWavesTsunamiMath::SampleOceanMeters(SampleMeters, Seconds, Sim->TsunamiParams).ElevationMeters;
	const double H1 = FTheWavesTsunamiMath::SampleOceanMeters(SampleMeters, FMath::Max(0.0, Seconds - 0.19), Sim->TsunamiParams).ElevationMeters;
	const double H2 = FTheWavesTsunamiMath::SampleOceanMeters(SampleMeters, FMath::Max(0.0, Seconds - 0.42), Sim->TsunamiParams).ElevationMeters;
	return H0 * 0.58 + H1 * 0.29 + H2 * 0.13;
}

void ATheWavesTallShipActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	SyncShipMotion(DeltaTime);
}

void ATheWavesTallShipActor::SyncShipMotion(float DeltaTime)
{
	UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim)
	{
		return;
	}

	const double Seconds = Sim->SimTime;
	if (FMath::IsNearlyEqual(LastSampledSimTime, Seconds) && DeltaTime > 0.0f)
	{
		LastFrameDeltaTransform = FTransform::Identity;
		LastFrameDeltaLocation = FVector::ZeroVector;
		LastFrameDeltaYawDeg = 0.0f;
		LastFrameOldTransform = GetActorTransform();
		LastFrameNewTransform = LastFrameOldTransform;
		bHasValidFrameDelta = false;
		return;
	}

	const FTransform OldTransform = GetActorTransform();
	const double SimDt = (LastSampledSimTime >= 0.0) ? FMath::Clamp(Seconds - LastSampledSimTime, 0.0, 0.25) : 0.0;
	LastSampledSimTime = Seconds;

	const FVector2D CurrentCenter = BerthCenterMeters + MooringOffsetMeters;
	const FTheWavesWaveSample CenterSample = FTheWavesTsunamiMath::SampleOceanMeters(CurrentCenter, Seconds, Sim->TsunamiParams);
	LocalWaterElevationMeters = static_cast<float>(CenterSample.ElevationMeters);
	VerticalLiftSpeedMetersPerSec = static_cast<float>(CenterSample.VerticalVelocity);

	// Mooring spring constraint responding to horizontal wave transport
	if (SimDt > 0.0)
	{
		const bool Released=CenterSample.EventHeightMeters>6.;
		const FVector2D HydroForce = Released ? CenterSample.HorizontalFlow.GetSafeNormal()*FMath::Min(12.,CenterSample.HorizontalFlow.Size())*.054 : FVector2D::ZeroVector;
		const FVector2D SpringAccel = HydroForce - MooringOffsetMeters * (Released?0.:MooringStiffness) - MooringVelocityMeters * (Released?.89:MooringDamping);
		MooringVelocityMeters += SpringAccel * SimDt;
		MooringOffsetMeters += MooringVelocityMeters * SimDt;
		const double Excursion = MooringOffsetMeters.Size();
		const double Limit=Released?32.:FMath::Max(double(MaxMooringExcursionMeters),32.);
		if (Excursion > Limit)
		{
			MooringOffsetMeters *= (Limit / Excursion);
			MooringVelocityMeters *= 0.5;
		}
	}

	// 4-point damped hull buoyancy sample (bow, stern, port, starboard)
	const double CosYaw = FMath::Cos(BaseYawRad);
	const double SinYaw = FMath::Sin(BaseYawRad);
	auto RotateOffset = [CosYaw, SinYaw](const FVector2D& V) -> FVector2D
	{
		return FVector2D(V.X * CosYaw - V.Y * SinYaw, V.X * SinYaw + V.Y * CosYaw);
	};

	const FVector2D Offsets[4] = {
		FVector2D(0.0, -ShipSampleLength),
		FVector2D(0.0,  ShipSampleLength),
		FVector2D(-ShipSampleBeam, 0.0),
		FVector2D( ShipSampleBeam, 0.0)
	};

	double Levels[4];
	for (int32 i = 0; i < 4; ++i)
	{
		Levels[i] = SampleDampedHeight(CurrentCenter + RotateOffset(Offsets[i]), Seconds);
	}

	const double MeanElevation = (Levels[0] + Levels[1] + (Levels[2] + Levels[3]) * 1.35) / 4.7;
	const double PitchRad = FMath::Clamp(FMath::Atan2(Levels[0] - Levels[1], 2.0 * ShipSampleLength), -ShipMaxPitchRad, ShipMaxPitchRad);
	const double RollRad = FMath::Clamp(FMath::Atan2(Levels[3] - Levels[2], 2.0 * ShipSampleBeam), -ShipMaxRollRad, ShipMaxRollRad);

	CurrentPitchRad = static_cast<float>(PitchRad);
	CurrentRollRad = static_cast<float>(RollRad);

	// A causal heave response to distributed buoyancy. The hull cannot
	// instantaneously follow a breaking front. Sample history in simulation
	// seconds so pause, time jumps and slow frames use the same response.
	const double Load = FTheWavesTsunamiMath::SmoothStep(.8,6.,CenterSample.VerticalVelocity);
	const double Lag = .74*Load;
	const double Aft = SampleDampedHeight(CurrentCenter,FMath::Max(0.,Seconds-Lag));
	const double Earlier = SampleDampedHeight(CurrentCenter,FMath::Max(0.,Seconds-1.65*Lag));
	const double DeckYMeters = FreeboardMeters + .24*MeanElevation + .48*Aft + .28*Earlier;
	const FVector NewLocationUE = FTheWavesTsunamiMath::GodotMetersToUE(FVector(CurrentCenter.X, DeckYMeters, CurrentCenter.Y));

	// Bow is local -Y. Positive UE roll lifts the bow and pitch lifts +X.
	const FRotator NewRotationUE(
		static_cast<float>(FMath::RadiansToDegrees(RollRad)),
		static_cast<float>(FMath::RadiansToDegrees(BaseYawRad)),
		static_cast<float>(FMath::RadiansToDegrees(PitchRad)));

	const FTransform NewTransform(NewRotationUE, NewLocationUE, GetActorScale3D());
	SetActorTransform(NewTransform, false, nullptr, ETeleportType::TeleportPhysics);

	LastFrameOldTransform = OldTransform;
	LastFrameNewTransform = NewTransform;
	LastFrameDeltaTransform = OldTransform.Inverse() * NewTransform;
	LastFrameDeltaLocation = NewTransform.GetLocation() - OldTransform.GetLocation();
	LastFrameDeltaYawDeg = FMath::FindDeltaAngleDegrees(OldTransform.Rotator().Yaw, NewTransform.Rotator().Yaw);
	bHasValidFrameDelta = (DeltaTime > 0.0f);

	// Update hull impact & deck wash telemetry
	FVector2D SideForce = FVector2D::ZeroVector;
	double Wash = 0.0;
	double Wet = 0.0;
	if (Sim->TsunamiParams.bActive)
	{
		const FVector2D HullNormal = RotateOffset(FVector2D(1.0, 0.0));
		for (int32 i = 0; i < 2; ++i)
		{
			const double Side = (i == 0) ? -1.0 : 1.0;
			const FVector2D SamplePt = CurrentCenter + RotateOffset(FVector2D(Side * 7.25, -6.0));
			const FTheWavesWaveSample Local = FTheWavesTsunamiMath::SampleOceanMeters(SamplePt, Seconds, Sim->TsunamiParams);
			const FVector2D WaveDir = FTheWavesTsunamiMath::LocalDirection(SamplePt, Seconds, Sim->TsunamiParams);
			const double Incidence = FMath::Lerp(
				FMath::Abs(FVector2D::DotProduct(WaveDir, HullNormal)),
				FMath::Abs(FVector2D::DotProduct(Local.HorizontalFlow.GetSafeNormal(), HullNormal)),
				0.30);
			const double Rise = FTheWavesTsunamiMath::SmoothStep(0.17, 5.1, Local.VerticalVelocity) * (0.85 + Incidence * 0.32);
			const double Head = FTheWavesTsunamiMath::SmoothStep(0.4, 13.0, Local.ElevationMeters - Sim->TsunamiParams.SeaLevel);
			const double NearHull = FTheWavesTsunamiMath::SmoothStep(-6.0, -1.0, Local.ElevationMeters - DeckYMeters);
			const double ForceVal = FMath::Clamp(Rise * 0.90 + Head * NearHull * 0.27, 0.0, 1.0);
			if (i == 0) SideForce.X = ForceVal;
			else SideForce.Y = ForceVal;
		}
		Wash = FTheWavesTsunamiMath::SmoothStep(0.40, 0.88, FMath::Max(SideForce.X, SideForce.Y)) * 0.76;
		const double SignedDist = FTheWavesTsunamiMath::SignedDistance(CurrentCenter, Seconds, Sim->TsunamiParams);
		const double LocalAge = -SignedDist / FMath::Max(Sim->TsunamiParams.Speed, 0.01);
		const double HistCrest = FTheWavesTsunamiMath::SampleOceanMeters(CurrentCenter, FMath::Max(0.0, Seconds - LocalAge), Sim->TsunamiParams).ElevationMeters;
		const double Soaked = FTheWavesTsunamiMath::SmoothStep(8.0, 26.0, HistCrest);
		Wet = FMath::Max(Wash, Soaked * FTheWavesTsunamiMath::SmoothStep(-0.8, 6.0, LocalAge)
			* (1.0 - FTheWavesTsunamiMath::SmoothStep(68.0, 155.0, LocalAge)) * 0.52);
	}

	HullImpact = SideForce;
	DeckWashIntensity = static_cast<float>(Wash);
	DeckWetness = static_cast<float>(FMath::Max(Wet, static_cast<double>(Sim->RainIntensity) * 0.46));
}

FVector ATheWavesTallShipActor::ComputeCarriedWorldDelta(const FVector& WorldPos) const
{
	if (!bHasValidFrameDelta)
	{
		return FVector::ZeroVector;
	}
	const FVector LocalOnOld = LastFrameOldTransform.InverseTransformPosition(WorldPos);
	const FVector CarriedWorld = LastFrameNewTransform.TransformPosition(LocalOnOld);
	return CarriedWorld - WorldPos;
}

FTransform ATheWavesTallShipActor::GetDeckSpawnTransformUE() const
{
	// Port-side sightline clear of the foremast and gun positions.
	const FVector LocalOffsetUE(92.0, -590.0, 94.0);
	const FVector WorldPos = GetActorTransform().TransformPosition(LocalOffsetUE);
	const FRotator WorldRot(-2.0f, GetActorRotation().Yaw - 16.0f, 0.0f);
	return FTransform(WorldRot, WorldPos);
}
