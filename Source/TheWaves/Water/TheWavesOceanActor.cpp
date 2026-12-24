#include "Water/TheWavesOceanActor.h"

#include "Async/ParallelFor.h"
#include "Traffic/DistrictRoad.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "Ship/TheWavesTallShipActor.h"
#include "Kismet/KismetMaterialLibrary.h"
#include "Materials/MaterialInterface.h"
#include "Materials/MaterialParameterCollection.h"
#include "ProceduralMeshComponent.h"
#include "Simulation/TheWavesSimulationSubsystem.h"
#include "Simulation/TheWavesTsunamiMath.h"

void BuildHarbour(AActor* Owner,FUrbanBreaker& Breaker);

namespace
{
	// Key front-row CBD skyscrapers & coastal avenue flanks for smooth flood channeling, wake foam & impact spray (Godot XZ metres)
	struct FUrbanWakeObstacle
	{
		double X;
		double Y;
		double RadiusM;
	};

	static constexpr FUrbanWakeObstacle UrbanObstacles[] = {
		{ -195, -806, 12 },
		{ -141, -806, 12 },
		{ -87, -806, 12 },
		{ -33, -806, 12 },
		{ 21, -806, 12 },
		{ 75, -806, 12 },
		{ 129, -806, 12 },
		{ 183, -806, 12 },
		{ 237, -806, 12 },
		{ 291, -806, 12 },
		{ 345, -806, 12 },
		{ -195, -760, 12 },
		{ -141, -760, 12 },
		{ -87, -760, 12 },
		{ -33, -760, 12 },
		{ 21, -760, 12 },
		{ 75, -760, 12 },
		{ 129, -760, 12 },
		{ 183, -760, 12 },
		{ 237, -760, 12 },
		{ 291, -760, 12 },
		{ 345, -760, 12 },
		{ -195, -714, 12 },
		{ -141, -714, 12 },
		{ -87, -714, 12 },
		{ -33, -714, 12 },
		{ 21, -714, 12 },
		{ 75, -714, 12 },
		{ 129, -714, 12 },
		{ 183, -714, 12 },
		{ 237, -714, 12 },
		{ 291, -714, 12 },
		{ 345, -714, 12 },
		{ -195, -668, 12 },
		{ -141, -668, 12 },
		{ -87, -668, 12 },
		{ -33, -668, 12 },
		{ 21, -668, 12 },
		{ 75, -668, 12 },
		{ 129, -668, 12 },
		{ 183, -668, 12 },
		{ 237, -668, 12 },
		{ 291, -668, 12 },
	};

	// C2-continuous quintic smoothstep for silky curved wave profiles with zero facets or kinks
	FORCEINLINE double QuinticSmooth(double Edge0, double Edge1, double X)
	{
		if (FMath::IsNearlyEqual(Edge0, Edge1))
		{
			return X < Edge0 ? 0.0 : 1.0;
		}
		const double T = FMath::Clamp((X - Edge0) / (Edge1 - Edge0), 0.0, 1.0);
		return T * T * T * (T * (T * 6.0 - 15.0) + 10.0);
	}
}

ATheWavesOceanActor::ATheWavesOceanActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = true;

	OceanMesh = CreateDefaultSubobject<UProceduralMeshComponent>(TEXT("OceanMesh"));
	RootComponent = OceanMesh;
	OceanMesh->bUseAsyncCooking = false;
	OceanMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	OceanMesh->SetCastShadow(true);
	OceanMesh->bAffectDynamicIndirectLighting = false;
	OceanMesh->bAffectDistanceFieldLighting = false;
	OceanMesh->bReceivesDecals = false;
	OceanMesh->bNeverDistanceCull = true;

	BreakingSprayInstances = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("BreakingSprayInstances"));
	BreakingSprayInstances->SetupAttachment(RootComponent);
	BreakingSprayInstances->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	BreakingSprayInstances->SetCastShadow(false);
	BreakingSprayInstances->bAffectDynamicIndirectLighting = false;
	BreakingSprayInstances->bAffectDistanceFieldLighting = false;
	BreakingSprayInstances->bReceivesDecals = false;
	BreakingSprayInstances->bNeverDistanceCull = true;
}

void ATheWavesOceanActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	SetActorLocation(FVector::ZeroVector);
	SetActorRotation(FRotator::ZeroRotator);
	SetActorScale3D(FVector::OneVector);
	EnsureAssetsLoaded();
	BuildBaseGrid();
	ForceUpdateOcean();
}

void ATheWavesOceanActor::BeginPlay()
{
	Super::BeginPlay();
	OceanMesh->SetCastShadow(true);
	BuildHarbour(this,Breaker);
    Cargo=NewObject<UInstancedStaticMeshComponent>(this);
    Cargo->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,TEXT("/Engine/BasicShapes/Cube.Cube")));
    if(auto* Boards=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Materials/MI_OakShipPlanks.MI_OakShipPlanks"))) Cargo->SetMaterial(0,Boards);
    Cargo->SetCollisionEnabled(ECollisionEnabled::NoCollision);
    Cargo->SetCastShadow(false);
    Cargo->RegisterComponent();
    CargoPositions.SetNum(80);
    for(int J=0;J<80;++J) Cargo->AddInstance(FTransform(FVector(0,0,-8000)));
	for(TActorIterator<AActor> It(GetWorld());It;++It)
	{
		auto* Part=It->FindComponentByClass<UStaticMeshComponent>();
		if(!Part || !Part->GetStaticMesh()) continue;
		const FString Name=Part->GetStaticMesh()->GetName();
		// Legacy cooked tower ends coplanar with the shell carpet. The separate
        // hidden floor collider stays at 33 m and remains the walkable base.
        const FBox Bounds=Part->Bounds.GetBox();
        if(Name==TEXT("Cube") && Bounds.GetCenter().Size2D()<1. &&
           Bounds.GetExtent().Equals(FVector(320,320,1562.5),.1) && FMath::Abs(Bounds.Max.Z-3300.)<.1)
        {
            Part->SetMobility(EComponentMobility::Movable);
            It->AddActorWorldOffset(FVector(0,0,-4));
            UE_LOG(LogTemp,Display,TEXT("Apartment slab recessed below carpet"));
        }
        if(Name.Contains(TEXT("hanging_picture_frame")))
		{
			Part->SetMobility(EComponentMobility::Movable);
			It->AddActorWorldRotation(FRotator(0,180,0));
			It->AddActorWorldOffset(FVector(4,0,0));
		}
		if(Name.Contains(TEXT("ship_pinnace_sails"))) Part->SetVisibility(false);
	}
#if !UE_BUILD_SHIPPING
	if (FParse::Param(FCommandLine::Get(),TEXT("WaterBench")))
	{
		// Isolate one facade. The test spans a spatial cell boundary.
		FUrbanBreaker Test;
		Test.Add(0.,0.,14.,16.,16.);
		const auto Front=Test.Sample({0.,-8.},7.,10.,4.,1.);
		const auto Rear=Test.Sample({0.,12.},7.,10.,4.,1.);
		const auto Left=Test.Sample({-8.,0.},7.,10.,4.,1.);
		const auto Right=Test.Sample({8.,0.},7.,10.,4.,1.);
		const auto Flooded=Test.Sample({0.,-8.},25.,10.,4.,1.);
		const bool bValid=Front.Head>Rear.Head && Rear.Shadow>Front.Shadow &&
			Left.Jet<0. && Right.Jet>0. && Flooded.Head==0. && Flooded.Foam==0. &&
			!Breaker.Lots.IsEmpty();
		UE_LOG(LogTemp,Display,TEXT("FacadeResponse %s head=%.2f wake=%.2f jets=%.2f/%.2f overtopped=%.2f"),
			bValid?TEXT("PASS"):TEXT("FAIL"),Front.Head,Rear.Shadow,Left.Jet,Right.Jet,Flooded.Head);
	}
#endif
	UE_LOG(LogTemp,Display,TEXT("Wave interaction footprints: %d"),Breaker.Lots.Num());
	TActorIterator<ATheWavesTallShipActor> It(GetWorld());
	if (It)
	{
		Vessel = *It;
		AddTickPrerequisiteActor(*It);
	}
	EnsureAssetsLoaded();
	if (!bGridInitialized)
	{
		BuildBaseGrid();
	}
	ForceUpdateOcean();
}

void ATheWavesOceanActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	ForceUpdateOcean();
}

void ATheWavesOceanActor::EnsureAssetsLoaded()
{
	if (!OceanMaterial)
	{
		OceanMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Water/M_TheWaves_Ocean.M_TheWaves_Ocean"));
	}
	if (OceanMaterial && OceanMesh)
	{
		OceanMesh->SetMaterial(0, OceanMaterial);
	}

	if (!WaterMPC)
	{
		WaterMPC = LoadObject<UMaterialParameterCollection>(nullptr, TEXT("/Game/Water/MPC_TheWavesWater.MPC_TheWavesWater"));
	}

	if (!BreakingSprayMaterial)
	{
		BreakingSprayMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/VFX/M_TheWaves_BreakingSpray.M_TheWaves_BreakingSpray"));
	}

	if (BreakingSprayInstances)
	{
		if (!BreakingSprayInstances->GetStaticMesh())
		{
			if (UStaticMesh* PlaneMesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane")))
			{
				BreakingSprayInstances->SetStaticMesh(PlaneMesh);
			}
		}
		if (BreakingSprayMaterial)
		{
			BreakingSprayInstances->SetMaterial(0, BreakingSprayMaterial);
		}
		BreakingSprayInstances->SetCastShadow(false);
		BreakingSprayInstances->bAffectDynamicIndirectLighting = false;
		BreakingSprayInstances->bAffectDistanceFieldLighting = false;
	}
}

double ATheWavesOceanActor::MapGridCoordX(double U)
{
	// U in [-1, 1] -> dense across [-550m, +450m] (city, river bend, tall ship), stretching smoothly to +/- 2600m
	const double LinearPart = U * 365.0;
	const double CubicPart = U * U * U * 2235.0;
	return (LinearPart + CubicPart - 40.0) * FTheWavesTsunamiMath::MetersToCm;
}

double ATheWavesOceanActor::MapDynamicGridCoordY(double V, double CrestFrontYM, bool bEventActive)
{
	// Domain: [-3200m far ocean horizon, +1200m inland edge]
	static constexpr double YMin = -3200.0;
	static constexpr double YMax = 1200.0;

	double MetersY = 0.0;

	if (bEventActive)
	{
		// Dynamic Front-Following High-Res Grid:
		// 45% of all Y rows (V in [0.27, 0.72]) cluster tightly (~1.8m-3.0m spacing) around the moving CrestFrontYM!
		// This eliminates coarse-grid vertical column stretching and yields a silky smooth curling breaking wave face.
		static constexpr double V0 = 0.27;
		static constexpr double V1 = 0.72; // V1 - V0 = 0.45 (45% of rows)

		const double FocusY = FMath::Clamp(CrestFrontYM, -2650.0, 820.0);
		const double BandMin = FMath::Max(YMin + 140.0, FocusY - 125.0);
		const double BandMax = FMath::Min(YMax - 140.0, FocusY + 95.0);

		if (V < V0)
		{
			const double T = (V0 - V) / V0; // 0 at BandMin, 1 at YMin
			const double Span = BandMin - YMin;
			MetersY = BandMin - Span * (0.26 * T + 0.74 * T * T);
		}
		else if (V <= V1)
		{
			const double S = (V - V0) / (V1 - V0); // 0..1 across high-res crest band
			// Gentle cubic concentration right at the breaking face center (~1.8m spacing at crest, ~3.4m at band edges)
			const double C = S * 2.0 - 1.0; // -1..1
			const double WarpedS = 0.5 + 0.5 * (0.72 * C + 0.28 * C * C * C);
			MetersY = FMath::Lerp(BandMin, BandMax, WarpedS);
		}
		else
		{
			const double T = (V - V1) / (1.0 - V1); // 0 at BandMax, 1 at YMax
			const double Span = YMax - BandMax;
			MetersY = BandMax + Span * (0.26 * T + 0.74 * T * T);
		}
	}
	else
	{
		// Ordinary ocean: dense across river bend, tall ship berth, coast, highway, apartment & rooftop
		if (V < 0.24)
		{
			const double T = (0.24 - V) / 0.24;
			MetersY = -1150.0 - (T * 650.0 + T * T * 1400.0);
		}
		else if (V <= 0.86)
		{
			const double T = (V - 0.24) / 0.62;
			MetersY = FMath::Lerp(-1150.0, 340.0, T);
		}
		else
		{
			const double T = (V - 0.86) / 0.14;
			MetersY = 340.0 + (T * 360.0 + T * T * 500.0);
		}
	}

	return MetersY * FTheWavesTsunamiMath::MetersToCm;
}

void ATheWavesOceanActor::BuildBaseGrid()
{
	// Serialized map actors may still carry the earlier grid defaults.
	#if !UE_BUILD_SHIPPING
	const bool SmallGrid = FParse::Param(FCommandLine::Get(), TEXT("SmallSurface"));
#else
	const bool SmallGrid = false;
#endif
	GridCountX = SmallGrid ? 96 : 432;
	GridCountY = SmallGrid ? 128 : 272;
	const int32 NX = FMath::Clamp(GridCountX, 32, 640) + 11;
	const int32 NY = FMath::Clamp(GridCountY, 32, 384);
	const int32 TotalVerts = NX * NY;

	BaseXCm.SetNumUninitialized(NX);
	RowYCm.SetNumUninitialized(NY);
	Vertices.SetNumUninitialized(TotalVerts);
	Normals.SetNumUninitialized(TotalVerts);
	UVs.SetNumUninitialized(TotalVerts);
	VertexColors.SetNumUninitialized(TotalVerts);

	// Keep a fine strip through the mooring even as the crest moves inland.
	const int32 BaseCount = NX - 11;
	for (int32 Ix = 0; Ix < BaseCount; ++Ix)
	{
		const double U = (static_cast<double>(Ix) / (BaseCount - 1)) * 2.0 - 1.0;
		BaseXCm[Ix] = MapGridCoordX(U);
	}
	for (int32 I = 0; I < 11; ++I)
		BaseXCm[BaseCount+I] = (FTheWavesTsunamiMath::ShipCenterX + (I-5)*3.)*100.;
	BaseXCm.Sort();

	for (int32 Iy = 0; Iy < NY; ++Iy)
	{
		const double V = static_cast<double>(Iy) / static_cast<double>(NY - 1);
		RowYCm[Iy] = MapDynamicGridCoordY(V, -500.0, false);
	}

	for (int32 Iy = 0; Iy < NY; ++Iy)
	{
		const double YCm = RowYCm[Iy];
		for (int32 Ix = 0; Ix < NX; ++Ix)
		{
			const double XCm = BaseXCm[Ix];
			const int32 Idx = Iy * NX + Ix;

			Vertices[Idx] = FVector(XCm, YCm, 0.0);
			Normals[Idx] = FVector::UpVector;
			UVs[Idx] = FVector2D(static_cast<float>(XCm * 0.0005), static_cast<float>(YCm * 0.0005));
			VertexColors[Idx] = FLinearColor(0.0f, 0.0f, 0.1f, 0.0f);
		}
	}

	// Build initial triangle index buffer, omitting ANY quad overlapping the dry Apartment interior footprint (+/-3.45m)
	Triangles.Reset((NX - 1) * (NY - 1) * 6);
	const double DryHalfCm = (FTheWavesTsunamiMath::ApartmentHalfWidth + 0.45) * FTheWavesTsunamiMath::MetersToCm;
	uint64 ExcludedHash = 14695981039346656037ULL;

	for (int32 Iy = 0; Iy < NY - 1; ++Iy)
	{
		const double MinY = FMath::Min(RowYCm[Iy], RowYCm[Iy + 1]);
		const double MaxY = FMath::Max(RowYCm[Iy], RowYCm[Iy + 1]);
		const bool bRowOverlapsApt = (MaxY > -DryHalfCm && MinY < DryHalfCm);

		for (int32 Ix = 0; Ix < NX - 1; ++Ix)
		{
			const double MinX = FMath::Min(BaseXCm[Ix], BaseXCm[Ix + 1]);
			const double MaxX = FMath::Max(BaseXCm[Ix], BaseXCm[Ix + 1]);
			if (bRowOverlapsApt && MaxX > -DryHalfCm && MinX < DryHalfCm)
			{
				ExcludedHash ^= static_cast<uint64>((Iy << 12) | Ix);
				ExcludedHash *= 1099511628211ULL;
				continue;
			}

			const int32 I00 = Iy * NX + Ix;
			const int32 I10 = I00 + 1;
			const int32 I01 = I00 + NX;
			const int32 I11 = I01 + 1;

			// Counter-clockwise winding facing +Z up in UE5 left-handed coordinates
			Triangles.Add(I00);
			Triangles.Add(I01);
			Triangles.Add(I10);

			Triangles.Add(I10);
			Triangles.Add(I01);
			Triangles.Add(I11);
		}
	}

	LastExcludedQuadHash = ExcludedHash;

	if (OceanMesh)
	{
		TArray<FProcMeshTangent> EmptyTangents;
		OceanMesh->CreateMeshSection_LinearColor(
			0,
			Vertices,
			Triangles,
			Normals,
			UVs,
			VertexColors,
			EmptyTangents,
			false // No physics collision needed
		);
		if (OceanMaterial)
		{
			OceanMesh->SetMaterial(0, OceanMaterial);
		}
	}

	bGridInitialized = true;
}

void ATheWavesOceanActor::ForceUpdateOcean()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	if (!bGridInitialized)
	{
		BuildBaseGrid();
	}

	const UTheWavesSimulationSubsystem* Sim = World->GetSubsystem<UTheWavesSimulationSubsystem>();
	if (!Sim)
	{
		return;
	}

#if !UE_BUILD_SHIPPING
	static const bool Bench = FParse::Param(FCommandLine::Get(), TEXT("WaterBench"));
	if (Bench && Sim->SimTime >= 66.)
	{
		static const bool Freeze = FParse::Param(FCommandLine::Get(), TEXT("FreezeSurface"));
		static const bool Small = FParse::Param(FCommandLine::Get(), TEXT("SmallSurface"));
		if (Small) { GridCountX = 96; GridCountY = 128; }
		const double Start = FPlatformTime::Seconds();
		if (!Freeze || Sim->SimTime < 69.) UpdateOceanGeometry(Sim);
		const double End = FPlatformTime::Seconds();
		UpdateMaterialParameters(Sim);
		UpdateBreakingSpray(Sim);
		UE_LOG(LogTemp, Display, TEXT("SurfaceBench %.4f %.6f %.3f %.3f %dx%d"), Sim->SimTime, Start, (End-Start)*1000., (FPlatformTime::Seconds()-End)*1000., GridCountX, GridCountY);
		return;
	}
#endif
	UpdateOceanGeometry(Sim);
	UpdateMaterialParameters(Sim);
	UpdateBreakingSpray(Sim);
}

void ATheWavesOceanActor::UpdateOceanGeometry(const UTheWavesSimulationSubsystem* Sim)
{
	if (!OceanMesh || BaseXCm.IsEmpty() || RowYCm.IsEmpty())
	{
		return;
	}

	const int32 NX = FMath::Clamp(GridCountX, 32, 640) + 11;
	const int32 NY = FMath::Clamp(GridCountY, 32, 384);
	if (BaseXCm.Num() != NX || RowYCm.Num() != NY)
	{
		BuildBaseGrid();
	}

	const double Seconds = Sim->SimTime;
	const double Clarity = Sim->WaterClarity;
	const FTheWavesTsunamiParams Params = Sim->TsunamiParams;
	const FVector2D WaveDir = FTheWavesTsunamiMath::Direction(Params.HeadingDegrees);
	const FVector2D WaveCross(WaveDir.Y, -WaveDir.X);
	const double CrestH = FMath::Max(Params.CrestHeight, 1.0);
	const double CrestFrontYM = Sim->GetCrestFrontUEY() * FTheWavesTsunamiMath::CmToMeters;
	const int32 NumVerts = NX * NY;

	// Step 0: Dynamically warp Y-row distribution to track the advancing CrestFrontYM at 1.8m-3.0m resolution!
	for (int32 Iy = 0; Iy < NY; ++Iy)
	{
		const double V = static_cast<double>(Iy) / static_cast<double>(NY - 1);
		RowYCm[Iy] = MapDynamicGridCoordY(V, CrestFrontYM, Params.bActive);
	}

	// Check if the set of excluded dry-Apartment quads changed due to dynamic Y-row tracking
	const double DryHalfCm = Params.CrestHeight>40. && Params.bActive ? -100000. : (FTheWavesTsunamiMath::ApartmentHalfWidth + 0.45) * FTheWavesTsunamiMath::MetersToCm;
	uint64 ExcludedHash = 14695981039346656037ULL;
	for (int32 Iy = 0; Iy < NY - 1; ++Iy)
	{
		const double MinY = FMath::Min(RowYCm[Iy], RowYCm[Iy + 1]);
		const double MaxY = FMath::Max(RowYCm[Iy], RowYCm[Iy + 1]);
		if (MaxY > -DryHalfCm && MinY < DryHalfCm)
		{
			for (int32 Ix = 0; Ix < NX - 1; ++Ix)
			{
				const double MinX = FMath::Min(BaseXCm[Ix], BaseXCm[Ix + 1]);
				const double MaxX = FMath::Max(BaseXCm[Ix], BaseXCm[Ix + 1]);
				if (MaxX > -DryHalfCm && MinX < DryHalfCm)
				{
					ExcludedHash ^= static_cast<uint64>((Iy << 12) | Ix);
					ExcludedHash *= 1099511628211ULL;
				}
			}
		}
	}

	const FVector2D AptPosM(0.0, 0.0);
	const FVector2D RoofPosM(FTheWavesTsunamiMath::RooftopSiteX, FTheWavesTsunamiMath::RooftopSiteZ);
	// Snapshot the transform once on the game thread, after the ship tick.
	const bool HasHull = Vessel.IsValid();
	const FTransform Hull = HasHull ? Vessel->GetActorTransform() : FTransform::Identity;
	const FVector DeckUp = Hull.GetUnitAxis(EAxis::Z);
	const FVector2D ShipPosM = HasHull ? FVector2D(Hull.GetLocation())*.01 :
		FVector2D(FTheWavesTsunamiMath::ShipCenterX, FTheWavesTsunamiMath::ShipCenterZ);

	// Pass 1: Displace vertices with C2-continuous curved breaking wave profile, concave front scoop,
	// overhanging curling lip, rolling trailing swells, and rich foam/SSS vertex color channels
	ParallelFor(NumVerts, [&](int32 Idx)
	{
		const int32 Iy = Idx / NX;
		const int32 Ix = Idx % NX;
		const double BaseX = BaseXCm[Ix];
		const double BaseY = RowYCm[Iy];
		const FVector2D PointM(BaseX * FTheWavesTsunamiMath::CmToMeters, BaseY * FTheWavesTsunamiMath::CmToMeters);

		const FTheWavesWaveSample Sample = FTheWavesTsunamiMath::SampleOceanMeters(PointM, Seconds, Params);
		double ElevM = Sample.ElevationMeters;
		double DispXM = 0.0;
		double DispYM = 0.0;

		const double DistApt = FVector2D::Distance(PointM, AptPosM);
		const double DistRoof = FVector2D::Distance(PointM, RoofPosM);
		const double DistShip = FVector2D::Distance(PointM, ShipPosM);

		// Smooth safety attenuation near dry interior / hero structures so curling lip never clips indoors or creates cliffs
		const double AptSafe = QuinticSmooth(5.5, 19.0, DistApt);
		const double HeroSafe = AptSafe
			* QuinticSmooth(10.0, 22.0, DistRoof)
			* QuinticSmooth(12.0, 28.0, DistShip);

		const double SlopeMag = FMath::Sqrt(Sample.GradX * Sample.GradX + Sample.GradZ * Sample.GradZ);
		const double LeadingFace = QuinticSmooth(-0.02, 0.24, -(Sample.GradX * WaveDir.X + Sample.GradZ * WaveDir.Y));
		const double FlowSpd = Sample.HorizontalFlow.Size();

		double LocalRunupM = 0.0;
		double WakeFoamBoost = 0.0;
		double CurlIntensity = 0.0;
		double BreakingFaceFoam = 0.0;
		double BoreHead=0.;

		if (Params.bActive && Sample.EventHeightMeters > 0.35)
		{
			const double Dist = Sample.SignedDistanceMeters; // >0 ahead of crest, 0 at crest, <0 behind
			const double HeightRatio = FMath::Clamp(Sample.EventHeightMeters / CrestH, 0.0, 1.25);
			const double Lateral = FVector2D::DotProduct(WaveCross, PointM);

			// Rising shallow water entrains air before the main lip arrives.
			BoreHead=LeadingFace*QuinticSmooth(.5,3.,Sample.VerticalVelocity)
				*QuinticSmooth(.4,2.1,ElevM)*(1.-QuinticSmooth(.23,.49,HeightRatio));
			ElevM+=HeroSafe*BoreHead*(.62+.44*FMath::Sin(Lateral*.31-Dist*.32+Seconds*1.4));
			// 1A) Concave lower front-face scoop (sweeps smoothly inward & upward like a real plunging bore)
			const double ScoopBand = QuinticSmooth(8.0, 42.0, Dist) * (1.0 - QuinticSmooth(48.0, 108.0, Dist));
			const double ScoopBackM = -4.2 * ScoopBand * FMath::Clamp(HeightRatio * 1.4, 0.0, 1.0) * HeroSafe;
			ElevM -= 1.65 * ScoopBand * FMath::Clamp(HeightRatio * 1.3, 0.0, 1.0) * HeroSafe;

			// 1B) C2-continuous overhanging curling breaking lip
			const double FrontBand = QuinticSmooth(-40.0, -4.0, Dist) * (1.0 - QuinticSmooth(-4.0, 38.0, Dist));
			const double LipProfile = FMath::Pow(FMath::Clamp((HeightRatio - 0.32) / 0.68, 0.0, 1.0), 1.25);

			const double CurlMod = 0.80
				+ 0.20 * FMath::Sin(Lateral * 0.019 + Seconds * 0.72)
				+ 0.13 * FMath::Cos(Lateral * 0.047 - Seconds * 1.18)
				+ 0.07 * FMath::Sin(Lateral * 0.089 + Seconds * 1.65);

			const double CurlForwardM = FMath::Clamp(
				7.5 * FrontBand * LipProfile * (0.48 + 0.52 * Sample.CrestSteepness) * CurlMod * HeroSafe,
				0.0, 8.5);

			// Subtle downward-pitching lip tip right at the leading edge of the curl
			const double LipTipBand = QuinticSmooth(2.0, 14.0, Dist) * (1.0 - QuinticSmooth(14.0, 30.0, Dist));
			// Stagger individual shoulders along the front, fading at protected sites.
			ElevM += HeroSafe * FrontBand * LipProfile * (1.25 * FMath::Sin(.046*Lateral + Seconds*.71)
				+ .72 * FMath::Sin(.087*Lateral - Seconds*.83) + .25 * FMath::Cos(.126*Lateral + Seconds*1.07));
			ElevM -= 2.1 * LipTipBand * LipProfile * CurlMod * HeroSafe;

			// Pitch separate sections forward until gravity draws the lip
			// down. Modulate by the incident slope and local flow, allowing
			// unbroken water between adjacent tongues of whitewater.
			const double Phase=.105*Lateral-.94*Seconds+.88*FMath::Sin(.047*Lateral+.73*Seconds);
			const double Packet=QuinticSmooth(-.84,.76,FMath::Sin(Phase)+.34*FMath::Sin(.178*Lateral+Seconds));
			const double Throw=HeroSafe*QuinticSmooth(.14,.78,HeightRatio)*QuinticSmooth(1.,9.,FlowSpd)
				*(.27+.73*Packet)*FMath::Min(1.,CrestH/35.);
			const double Toe=Dist-9.-5.*Packet;
			const double Roll=(.45+Params.Aggression)*Throw*(1.-QuinticSmooth(0.,21.,FMath::Abs(Toe)));
			const double Plunge=Roll*QuinticSmooth(-6.,12.,Toe);
			// Tilt the breaking edge with depth. The crest runs ahead of the
            // face, then spills diagonally back into the trough.
            const double Fold=FrontBand*HeroSafe*FMath::Min(1.,CrestH/40.);
            const double CrossChop=FMath::Sin(Phase*1.8+.18*Dist-Seconds*.56);
            const double Sheet=Fold*LipProfile*(.6+.4*CrossChop);
            ElevM+=Roll*3.4-8.5*Plunge+Sheet*(1.3-1.9*Packet);

			const double NetForwardM = CurlForwardM + ScoopBackM + Roll*10.9 + Sheet*2.35;
			DispXM = WaveDir.X * NetForwardM + Sheet*CrossChop;
			DispYM = WaveDir.Y * NetForwardM;
			CurlIntensity = FMath::Clamp(CurlForwardM / 12.5 + Roll*.46, 0.0, 1.0);
			BreakingFaceFoam = FMath::Clamp((FrontBand * 0.53 + ScoopBand * 0.36 + Plunge*1.35) * LeadingFace * (0.45 + 0.55 * HeightRatio), 0.0, 1.0);

			// 1C) Rolling secondary trailing swells behind the breaking crest so the surge body moves fluidly
			const double TrailMask = QuinticSmooth(-16.0, -70.0, Dist) * (1.0 - QuinticSmooth(-280.0, -560.0, Dist));
			const double TrailingSwell = (
				1.55 * FMath::Sin(-Dist * 0.082 - Seconds * 1.35 + Lateral * 0.011)
				+ 0.82 * FMath::Cos(-Dist * 0.155 + Seconds * 1.85 - Lateral * 0.023)) * TrailMask * AptSafe;
			ElevM += TrailingSwell * HeroSafe;

			// 1D) Smooth organic bore turbulence on the churning front & top of the wave
			const double BoreTurb = (
				0.52 * FMath::Sin(PointM.X * 0.095 + PointM.Y * 0.085 - Seconds * 2.2)
				+ 0.34 * FMath::Cos(PointM.X * 0.19 - PointM.Y * 0.16 + Seconds * 2.9))
				* (0.35 + 0.65 * Sample.CrestSteepness)
				* QuinticSmooth(1.5, 10.0, Sample.EventHeightMeters)
				* AptSafe;
			ElevM += FMath::Clamp(BoreTurb, -1.0, 1.3)*HeroSafe;

			// 2) Smooth bounded local run-up collars around hero structures
			if (DistApt > 4.2 && DistApt < 24.0)
			{
				const double Collar = QuinticSmooth(4.2, 8.0, DistApt) * (1.0 - QuinticSmooth(10.0, 24.0, DistApt));
				LocalRunupM = FMath::Max(LocalRunupM, Collar * FTheWavesTsunamiMath::ComputeLocalRunupMeters(PointM, Seconds, Params, 6.0));
			}
			if (DistRoof > 9.0 && DistRoof < 28.0)
			{
				const double Collar = QuinticSmooth(9.0, 13.0, DistRoof) * (1.0 - QuinticSmooth(15.0, 28.0, DistRoof));
				LocalRunupM = FMath::Max(LocalRunupM, Collar * FTheWavesTsunamiMath::ComputeLocalRunupMeters(PointM, Seconds, Params, 10.0));
			}
			if (DistShip > 7.5 && DistShip < 38.0)
			{
				const double Collar = QuinticSmooth(7.5, 13.0, DistShip) * (1.0 - QuinticSmooth(18.0, 38.0, DistShip));
				LocalRunupM = FMath::Max(LocalRunupM, Collar * FTheWavesTsunamiMath::ComputeLocalRunupMeters(PointM, Seconds, Params, 12.0) * 0.72);
			}

			// 3) Urban avenue channeling & skyscraper bow-wave / leeward whitewater wakes
			if (PointM.Y > -850.0 && PointM.Y < 220.0 && PointM.X > -240.0 && PointM.X < 390.0)
			{
				const double FlowWeight = QuinticSmooth(1., 8., FlowSpd);
				const double AvenueMask = (1.0 - QuinticSmooth(8.0, 28.0, FMath::Abs(PointM.X - FTheWavesTsunamiMath::HighwayX)))
					* FlowWeight;
				const double AvenueChop = (0.42 * FMath::Sin(PointM.Y * 0.13 - Seconds * 3.6 + PointM.X * 0.16)) * AvenueMask * AptSafe;
				ElevM += AvenueChop;
				WakeFoamBoost = FMath::Max(WakeFoamBoost, AvenueMask * 0.52);
				if (PointM.Y > -360. && PointM.Y < 44.)
				{
					// Break up wash along the curved residential frontage.
					const int32 Road = PointM.X < -62 ? 2 : PointM.X < 15 ? 0 : PointM.X < 92 ? 1 : 3;
					const double Edge = FMath::Abs(PointM.X-DistrictRoad::Centre(Road,PointM.Y).X);
					const double Wash = FlowWeight * HeroSafe * (1.-QuinticSmooth(1.,8.,FMath::Abs(Edge-9.)));
					const double Ripple = .5+.5*FMath::Sin(.19*PointM.Y+.09*PointM.X-Seconds*2.2);
					WakeFoamBoost += Wash*(.3+.5*Ripple);
					ElevM += .42*Wash*Ripple;
				}

				// Only the nearest column can contribute (foam half-width 22 m,
				// grid pitch 54 m). Check adjacent rows for downstream wakes.
				if (PointM.Y < -625.)
				{
					const int32 Col = FMath::RoundToInt((PointM.X + 195.) / 54.);
					const int32 Row = FMath::RoundToInt((PointM.Y + 806.) / 46.);
					for (int32 R = FMath::Max(0, Row-1); R <= FMath::Min(3, Row+1); ++R)
					{
						const int32 Index = R*11 + Col;
						if (Col<0 || Col>=11 || Index>=int32(UE_ARRAY_COUNT(UrbanObstacles))) continue;
						const auto& Obs = UrbanObstacles[Index];
						const double DX = PointM.X - Obs.X;
						const double DY = PointM.Y - Obs.Y;
						const double DistSq = DX * DX + DY * DY;
						if (DistSq < 1800.0)
						{
							const double ObsDist = FMath::Sqrt(DistSq);
							const double BowCollar = (1.0 - QuinticSmooth(Obs.RadiusM * 0.7, Obs.RadiusM + 14.0, ObsDist))
							* QuinticSmooth(6.0, -10.0, DY) * FlowWeight;
							LocalRunupM = FMath::Max(LocalRunupM, BowCollar * FMath::Min(3.2, FlowSpd * FlowSpd / 19.62));

							const double WakeStream = (1.0 - QuinticSmooth(Obs.RadiusM * 0.55, Obs.RadiusM + 10.0, FMath::Abs(DX)))
							* QuinticSmooth(-4.0, 8.0, DY)
							* (1.0 - QuinticSmooth(18.0, 42.0, DY))
							* FlowWeight;
							WakeFoamBoost = FMath::Max(WakeFoamBoost, FMath::Max(BowCollar * 0.85, WakeStream * 0.75));
						}
					}
				}
			}


			// Sample at the displaced lip so pressure remains pinned to
			// facades as the adaptive ocean grid moves beneath the city.
			if (FlowSpd>1. && PointM.Y>-930. && PointM.Y<490. && ElevM>1.)
			{
				const auto Response=Breaker.Sample(PointM+FVector2D(DispXM,DispYM),
					ElevM,FlowSpd,Sample.VerticalVelocity,Seconds);
				const double Drive=QuinticSmooth(1.,8.,FlowSpd)*HeroSafe*QuinticSmooth(1.,4.,ElevM);
				LocalRunupM=FMath::Max(LocalRunupM,Drive*Response.Head);
				WakeFoamBoost=FMath::Max(WakeFoamBoost,Drive*Response.Foam);
				ElevM-=Drive*Response.Shadow;
				DispXM+=1.7*Drive*Response.Jet;
				DispYM-=.55*Drive*Response.Head;
			}
			LocalRunupM = FMath::Clamp(LocalRunupM, 0.0, 4.0);
			ElevM += LocalRunupM;
		}

		// Final displaced world position in cm
		const double FinalXCm = BaseX + DispXM * FTheWavesTsunamiMath::MetersToCm;
		const double FinalYCm = BaseY + DispYM * FTheWavesTsunamiMath::MetersToCm;
		// Estimate overtopping relative to the pitched deck and whiten the
		// rail contact without cutting holes in the crest.
		if (HasHull && DistShip < 43. && Params.bActive)
		{
			const FVector Delta(FinalXCm-Hull.GetLocation().X,FinalYCm-Hull.GetLocation().Y,0.);
			const double DeckZ = Hull.GetLocation().Z - (Delta | DeckUp) / DeckUp.Z;
			const FVector Local = Hull.InverseTransformPosition(FVector(FinalXCm, FinalYCm, DeckZ));
			const double Side = FMath::Abs(Local.X)*.01;
			const double Along = FMath::Abs(Local.Y)*.01;
			const double Seal = (1.-QuinticSmooth(7.,15.,Side)) * (1.-QuinticSmooth(17.,31.,Along));
			const double Excess = FMath::Max(0., ElevM - (DeckZ*.01 - .55));
			// Allow green water to cross the gunwales. Seal weights foam only.
			WakeFoamBoost += Seal * QuinticSmooth(0.,2.,Excess) * QuinticSmooth(3.,6.,Side);
		}
		const double FinalZCm = FMath::Clamp(ElevM, -15.0, 145.0) * FTheWavesTsunamiMath::MetersToCm;

		Vertices[Idx] = FVector(FinalXCm, FinalYCm, FinalZCm);
		// World-locked UVs so foam/ripple patterns NEVER swim as the dynamic Y-grid tracks the crest
		UVs[Idx] = FVector2D(static_cast<float>(FinalXCm * 0.0005), static_cast<float>(FinalYCm * 0.0005));
		Normals[Idx] = Sample.SurfaceNormalUE;

		// VertexColor encoding:
		// R = foam / churning whitewater, G = crest_translucency (emerald SSS), B = urban_turbidity, A = wet_runup
		const double UpperLip = QuinticSmooth(CrestH * 0.48, CrestH * 0.90, Sample.EventHeightMeters);
		const double ThinCrest = QuinticSmooth(CrestH * 0.34, CrestH * 0.88, Sample.EventHeightMeters);

		const bool bInland = PointM.Y > FTheWavesTsunamiMath::CoastZ;
		double RiverWeight = 0.0;
		if (PointM.Y >= FTheWavesTsunamiMath::CoastZ && PointM.Y <= FTheWavesTsunamiMath::RiverInlandZ)
		{
			const FVector2D RiverSec = FTheWavesTsunamiMath::RiverSection(PointM.Y);
			const double DistFromRiver = FMath::Abs(PointM.X - RiverSec.X);
			RiverWeight = 1.0 - QuinticSmooth(RiverSec.Y * 0.7, RiverSec.Y * 1.4, DistFromRiver);
		}

		const double UrbanTurbidity = bInland
			? FMath::Clamp(0.40 + 0.38 * QuinticSmooth(0.3, 8.0, Sample.EventHeightMeters) + 0.16 * RiverWeight, 0.0, 1.0)
			: FMath::Clamp(0.06 + 0.15 * Sample.CrestSteepness, 0.0, 0.38);

		const double FlowFoam = QuinticSmooth(3.5, 14.0, FlowSpd) * 0.45;
		const double Breakers = .5 + .23*FMath::Sin(PointM.X*.071 + Seconds*.64)
			+ .17*FMath::Sin(PointM.X*.139 - PointM.Y*.029 - Seconds*.93)
			+ .10*FMath::Cos(PointM.X*.31 + Seconds*.81);
		const double CrestFoam = FMath::Clamp(
			UpperLip * (0.11 + 0.29 * LeadingFace) +
			CurlIntensity * 0.62 +
			BreakingFaceFoam * 0.25 +
			static_cast<double>(Sample.CrestSteepness) * 0.29 +
			FlowFoam * (bInland ? 0.39 : 0.30) +
			QuinticSmooth(0.20, 2.0, LocalRunupM) * 0.68 +
			WakeFoamBoost * 0.81 + BoreHead*.89,
			0.0, 1.0);

		const double CrestSSS = FMath::Clamp(
			(ThinCrest * QuinticSmooth(0.04, 0.22, SlopeMag) * (0.32 + 0.68 * LeadingFace))
			+ CurlIntensity * 0.52,
			0.0, 1.0);

		const double RunupAlpha = FMath::Clamp(LocalRunupM / 2.4 + WakeFoamBoost * 0.52 + BreakingFaceFoam * 0.35 + BoreHead*.83, 0.0, 1.0);

		VertexColors[Idx] = FLinearColor(
			static_cast<float>(CrestFoam * (.57 + .43 * QuinticSmooth(.18,.73,Breakers))),
			static_cast<float>(FMath::Clamp(CrestSSS*.49 + .14*Clarity*ThinCrest + .85*QuinticSmooth(.86,1.,Sample.EventHeightMeters/CrestH)*QuinticSmooth(-20.,2.,Sample.SignedDistanceMeters),0.,1.)),
			static_cast<float>(FMath::Clamp(UrbanTurbidity*(1.62-1.5*Clarity),0.,1.)),
			static_cast<float>(RunupAlpha));
	});

	// Pass 2: Recompute smooth 3D normals from displaced high-res grid vertices
	ParallelFor(NY, [&](int32 Iy)
	{
		const int32 IyPrev = FMath::Max(Iy - 1, 0);
		const int32 IyNext = FMath::Min(Iy + 1, NY - 1);
		for (int32 Ix = 0; Ix < NX; ++Ix)
		{
			const int32 IxPrev = FMath::Max(Ix - 1, 0);
			const int32 IxNext = FMath::Min(Ix + 1, NX - 1);

			const FVector& VXPrev = Vertices[Iy * NX + IxPrev];
			const FVector& VXNext = Vertices[Iy * NX + IxNext];
			const FVector& VYPrev = Vertices[IyPrev * NX + Ix];
			const FVector& VYNext = Vertices[IyNext * NX + Ix];

			const FVector dX = VXNext - VXPrev;
			const FVector dY = VYNext - VYPrev;
			// UE5 left-handed Z-up: dX (+X) cross dY (+Y) = +Z up
			FVector N = FVector::CrossProduct(dX, dY).GetSafeNormal();
			if (N.IsNearlyZero())
			{
				N = FVector::UpVector;
			}
			// Keep overhanging curl normals facing outward/upward (prevent dark inverted shading)
			if (N.Z < -0.22f)
			{
				N = FVector(N.X, N.Y, 0.18f).GetSafeNormal();
			}
			// Blend the analytic slope with the mesh normal to soften grid bands.
			const int32 At = Iy*NX+Ix;
			const FVector Slope = Normals[At];
			Normals[At] = (N*.64 + Slope*.36).GetSafeNormal();
		}
	});

	TArray<FProcMeshTangent> EmptyTangents;
	if (ExcludedHash != LastExcludedQuadHash)
	{
		// Rebuild index buffer cleanly when the dynamic Y-grid shifts across the dry Apartment footprint
		Triangles.Reset((NX - 1) * (NY - 1) * 6);
		for (int32 Iy = 0; Iy < NY - 1; ++Iy)
		{
			const double MinY = FMath::Min(RowYCm[Iy], RowYCm[Iy + 1]);
			const double MaxY = FMath::Max(RowYCm[Iy], RowYCm[Iy + 1]);
			const bool bRowOverlapsApt = (MaxY > -DryHalfCm && MinY < DryHalfCm);

			for (int32 Ix = 0; Ix < NX - 1; ++Ix)
			{
				const double MinX = FMath::Min(BaseXCm[Ix], BaseXCm[Ix + 1]);
				const double MaxX = FMath::Max(BaseXCm[Ix], BaseXCm[Ix + 1]);
				if (bRowOverlapsApt && MaxX > -DryHalfCm && MinX < DryHalfCm)
				{
					continue;
				}

				const int32 I00 = Iy * NX + Ix;
				const int32 I10 = I00 + 1;
				const int32 I01 = I00 + NX;
				const int32 I11 = I01 + 1;

				Triangles.Add(I00);
				Triangles.Add(I01);
				Triangles.Add(I10);

				Triangles.Add(I10);
				Triangles.Add(I01);
				Triangles.Add(I11);
			}
		}
		LastExcludedQuadHash = ExcludedHash;
		OceanMesh->CreateMeshSection_LinearColor(
			0,
			Vertices,
			Triangles,
			Normals,
			UVs,
			VertexColors,
			EmptyTangents,
			false
		);
		if (OceanMaterial)
		{
			OceanMesh->SetMaterial(0, OceanMaterial);
		}
	}
	else
	{
		OceanMesh->UpdateMeshSection_LinearColor(
			0,
			Vertices,
			Normals,
			UVs,
			VertexColors,
			EmptyTangents
		);
	}
}

void ATheWavesOceanActor::UpdateMaterialParameters(const UTheWavesSimulationSubsystem* Sim)
{
	if (!WaterMPC)
	{
		return;
	}
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}

	// Sample directly outside the hero Apartment window (0, -310 cm, 3308 cm)
	const FVector AptWindowPosUE(0.0, -310.0, 3308.0);
	const FTheWavesWaveSample AptSample = FTheWavesTsunamiMath::SampleOceanUE(AptWindowPosUE, Sim->SimTime, Sim->TsunamiParams);
	const float GlassWaveElevCm = static_cast<float>(AptSample.GetElevationUECm());

	// Sample at the Tall Ship berth for deck wash intensity
	const FVector ShipPosUE(
		FTheWavesTsunamiMath::ShipCenterX * FTheWavesTsunamiMath::MetersToCm,
		FTheWavesTsunamiMath::ShipCenterZ * FTheWavesTsunamiMath::MetersToCm,
		FTheWavesTsunamiMath::ShipFreeboard * FTheWavesTsunamiMath::MetersToCm);
	const FTheWavesWaveSample ShipSample = FTheWavesTsunamiMath::SampleOceanUE(ShipPosUE, Sim->SimTime, Sim->TsunamiParams);
	const float DeckWash = Vessel.IsValid() ? Vessel->DeckWashIntensity : Sim->bEventTriggered
		? FMath::Clamp(static_cast<float>(ShipSample.CrestSteepness * 1.1 + FMath::Clamp(ShipSample.HorizontalFlow.Size() / 12.0, 0.0, 0.9)), 0.0f, 1.25f)
		: FMath::Clamp(Sim->WindStrength * 0.18f, 0.0f, 0.25f);

	// Continuous 24-hour daylight factor matching TheWavesWeatherActor
	const float Hour = FMath::Fmod(Sim->TimeOfDayHours + 24.0f, 24.0f);
	const float SunElev = FMath::Sin((Hour - 6.0f) / 12.0f * PI);
	const float DaylightFactor = FMath::Clamp((SunElev + 0.18f) / 0.85f, 0.0f, 1.0f);

	float WeatherStorm = 0.0f;
	float WeatherWetness = 0.0f;
	switch (Sim->WeatherMode)
	{
	case ETheWavesWeatherMode::Clear:
		WeatherStorm = FMath::Lerp(0.12f, 0.0f, FMath::Clamp(Sim->SkyClarity, 0.0f, 1.0f));
		WeatherWetness = 0.0f; // Dry matte asphalt before wave arrives!
		break;
	case ETheWavesWeatherMode::Windy:
		WeatherStorm = 0.16f;
		WeatherWetness = 0.0f; // Dry matte asphalt in Windy weather before wave arrives!
		break;
	case ETheWavesWeatherMode::Rainy:
		WeatherStorm = 0.30f;
		WeatherWetness = FMath::Clamp(Sim->RainIntensity * 0.35f, 0.0f, 0.42f);
		break;
	case ETheWavesWeatherMode::Severe:
		WeatherStorm = 0.56f;
		WeatherWetness = FMath::Clamp(0.85f + Sim->RainIntensity * 0.15f, 0.85f, 1.0f);
		break;
	}

	// Dynamic Dry-to-Wet street inundation:
	// Streets stay DRY (0.0) in Clear/Windy until the tsunami actually reaches the coastal avenue (-380m..-120m),
	// then smoothly ramp to 0.92-1.0 glossy wet and stay wet after inundation until simulation reset!
	if (!Sim->bEventTriggered || Sim->SimTime < 3.0)
	{
		LatchedFloodWetness = 0.0f;
	}
	else
	{
		const auto Street = FVector2D(FTheWavesTsunamiMath::HighwayX, -40.0);
		const auto StreetSample = FTheWavesTsunamiMath::SampleOceanMeters(Street, Sim->SimTime, Sim->TsunamiParams);
		const float CurrentFloodWet = static_cast<float>(QuinticSmooth(0.08, 1.2,
			StreetSample.ElevationMeters - FTheWavesTsunamiMath::RoadHeight));
		LatchedFloodWetness = FMath::Clamp(FMath::Max(LatchedFloodWetness, CurrentFloodWet), 0.0f, 1.0f);
	}

	const float CrestProximity = Sim->bEventTriggered
		? FMath::Clamp(1.0f - static_cast<float>(FMath::Abs(AptSample.SignedDistanceMeters) / 900.0), 0.0f, 1.0f)
		: 0.0f;
	const float StormDarkening = FMath::Clamp(WeatherStorm + CrestProximity * 0.24f, 0.0f, 0.85f);

	const float Wetness = FMath::Clamp(FMath::Max(WeatherWetness, LatchedFloodWetness), 0.0f, 1.0f);
	const float Turbidity = FMath::Clamp(0.22f + (Sim->bEventTriggered ? 0.45f : 0.0f) + Sim->RainIntensity * 0.14f, 0.0f, 1.0f);

	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("Time"), static_cast<float>(Sim->SimTime));
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("WaveElevation"), GlassWaveElevCm);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("CrestX"), static_cast<float>(Sim->GetCrestFrontUEY()));
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("Wetness"), Wetness);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("Turbidity"), Turbidity);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("SubmersionDepth"), Sim->RooftopSubmersionDepthMeters * 100.0f);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("WindStrength"), Sim->WindStrength);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("RainIntensity"), Sim->RainIntensity);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("StormDarkening"), StormDarkening);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("LightningFlash"), Sim->LightningFlash);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("DeckWash"), DeckWash);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("FlowSpeed"), static_cast<float>(AptSample.HorizontalFlow.Size()));
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("DaylightFactor"), DaylightFactor);
	UKismetMaterialLibrary::SetScalarParameterValue(World, WaterMPC, TEXT("WindowFloorZ"), 3308.0f);

	const FVector2D WaveDir = FTheWavesTsunamiMath::Direction(Sim->TsunamiParams.HeadingDegrees);
	UKismetMaterialLibrary::SetVectorParameterValue(World, WaterMPC, TEXT("WaveDirection"), FLinearColor(WaveDir.X, WaveDir.Y, 0.0f, 0.0f));
}

void ATheWavesOceanActor::UpdateBreakingSpray(const UTheWavesSimulationSubsystem* Sim)
{
	if (Cargo && (CargoClock<0 || CargoClock!=Sim->SimTime))
    {
        double Dt=FMath::Clamp(Sim->SimTime-CargoClock,0.,.25);
        TArray<FTransform> Batch;
        Batch.Reserve(CargoPositions.Num());
        for(int J=0;J<CargoPositions.Num();++J)
        {
            auto& Pos=CargoPositions[J];
            double Y=-349.+(J/4)*18.5;
            if(!Sim->bEventTriggered || CargoClock<0 || Sim->SimTime<CargoClock)
                Pos={DistrictRoad::Centre(J%4,Y).X+(J%3?-5.1:5.1),Y};
            const auto Water=FTheWavesTsunamiMath::SampleOceanMeters(Pos,Sim->SimTime,Sim->TsunamiParams);
            double Lift=QuinticSmooth(2.,3.,Water.ElevationMeters);
            Pos+=Water.HorizontalFlow*(Dt*Lift*.84);
            double Size=.55+.13*(J%5);
            double Z=FMath::Max(2.04+.5*Size,Water.ElevationMeters+.12);
            Batch.Add(FTransform(FRotator(19.*Lift*FMath::Sin(J+Sim->SimTime),J*79.+Lift*Sim->SimTime*31.,13.*Lift),
                FVector(Pos.X*100,Pos.Y*100,Z*100),FVector(Size,Size*.81,Size)));
        }
        Cargo->BatchUpdateInstancesTransforms(0,Batch,true,true,true);
        CargoClock=Sim->SimTime;
    }
    if (!BreakingSprayInstances || SprayCardCount <= 0)
	{
		return;
	}

	if (!Sim->bEventTriggered)
	{
		if (BreakingSprayInstances->GetInstanceCount() > 0)
		{
			BreakingSprayInstances->ClearInstances();
		}
		return;
	}

	if (BreakingSprayInstances->GetInstanceCount() != SprayCardCount)
	{
		BreakingSprayInstances->ClearInstances();
		TArray<FTransform> InitTransforms;
		InitTransforms.SetNum(SprayCardCount);
		BreakingSprayInstances->AddInstances(InitTransforms, false);
	}

	const double CrestYCm = Sim->GetCrestFrontUEY();
	const double T = Sim->SimTime;
	const double SpanXCm = 140000.0; // 1.40 km wide dense mist curtain across coast, river mouth & city

	// 75% of cards ride directly along the breaking crest lip; 25% explode upward around front-row skyscrapers on impact
	const int32 CrestCardCount = (SprayCardCount * 3) / 4;
	const int32 NumObstacles = UE_ARRAY_COUNT(UrbanObstacles);

	TArray<FTransform> Transforms;
	Transforms.SetNumUninitialized(SprayCardCount);

	for (int32 i = 0; i < SprayCardCount; ++i)
	{
		auto UnitPhase=[](double Value){return Value-FMath::FloorToDouble(Value);};
		const double Seed = UnitPhase(FMath::Sin(static_cast<double>(i) * 12.9898 + 1.23) * 43758.5453);
		const double Seed2 = UnitPhase(FMath::Sin(static_cast<double>(i) * 78.233 + 4.17) * 24634.6345);
		const double Life = UnitPhase(T * (0.22 + Seed * 0.16) + Seed * 7.31);
		const double LifeEnv = FMath::Sin(Life * PI); // Smooth 0 -> 1 -> 0 envelope so mist billows never pop

		if (i < CrestCardCount)
		{
			// Tier 1: Wide overlapping billowing vapor clouds riding RIGHT along the breaking crest lip
			const double Frac = (static_cast<double>(i) + 0.5) / static_cast<double>(CrestCardCount);
			const double XCm = (Frac - 0.5) * SpanXCm + FMath::Sin(T * 0.48 + i * 1.7) * 850.0;
			const double CrestBendCm = (1600.0 * FMath::Sin(XCm * 0.00012) + 600.0 * FMath::Sin(XCm * 0.00031));
			// Cluster right on the curling lip and spray forward into the trough
			const double ForwardCm = (Life * 1270.0 - 130.0) + (Seed2 - 0.5) * 1400.0;
			const double YCm = CrestYCm + CrestBendCm + ForwardCm;

			const FVector SamplePos(XCm, YCm, 0.0);
			const FTheWavesWaveSample Sample = FTheWavesTsunamiMath::SampleOceanUE(SamplePos, T, Sim->TsunamiParams);
			const double Breaking = QuinticSmooth(.5, 8., Sample.EventHeightMeters) *
				(.53 + .29*FMath::Sin(XCm*.00072 + T*.56) + .18*FMath::Sin(XCm*.0017 - T*.74));
			const double ZCm = Sample.GetElevationUECm() - 75. + LifeEnv * (165. + Seed * 365.) * Breaking;

			// Wide, luminous billowing mist clouds (22-36m wide, 10-18m tall)
			const float HeightScale = static_cast<float>((13.0 + Seed * 10.5) * (0.01 + LifeEnv * Breaking));
			const float WidthScale = static_cast<float>((31.0 + Seed2 * 16.0 + Life * 9.0) * (0.01 + LifeEnv * Breaking));

			const FRotator Rot(82.0f + static_cast<float>((Seed - 0.5) * 10.0), 90.0f + static_cast<float>((Seed2 - 0.5) * 34.0), 0.0f);
			Transforms[i] = FTransform(Rot, FVector(XCm, YCm, ZCm), FVector(HeightScale, WidthScale, 1.0f));
		}
		else
		{
			// Tier 2: Explosive upward spray plumes bursting around front-row CBD skyscrapers when the wave hits!
			const int32 LocalIdx = i - CrestCardCount;
			FUrbanWakeObstacle Obs = UrbanObstacles[(LocalIdx * 13) % NumObstacles];
			double Roof=40.;
			if (CrestYCm > -66400. && !Breaker.Lots.IsEmpty())
			{
				// Stable assignment by lot. Do not randomly reseed every tick.
				const auto& Lot=Breaker.Lots[(LocalIdx*137+7)%Breaker.Lots.Num()];
				Obs={Lot.Centre.X,Lot.Centre.Y,Lot.HalfDepth};
				Roof=Lot.Roof;
			}
			const FVector2D ObsPosM(Obs.X, Obs.Y);
			const FTheWavesWaveSample ObsSample = FTheWavesTsunamiMath::SampleOceanMeters(ObsPosM, T, Sim->TsunamiParams);

			// Release a burst as the front arrives, decay above the drowned street.
            const double ImpactStrength = (1. - QuinticSmooth(.72*Roof, Roof+2., ObsSample.ElevationMeters))
                * QuinticSmooth(1.8, FMath::Min(11.,Roof*.7), ObsSample.EventHeightMeters)
				* QuinticSmooth(2.0, 10.0, ObsSample.HorizontalFlow.Size());

			if (ImpactStrength < 0.04)
			{
				// Park cleanly below sea floor until the tsunami reaches this skyscraper
				Transforms[i] = FTransform(FRotator::ZeroRotator, FVector(0.0, 0.0, -50000.0), FVector(0.001f));
			}
			else
			{
				const double Angle = (Seed2 * 2.0 - 1.0) * 1.4; // Oceanward & flank spray fan
				const double SpreadM = Obs.RadiusM + 1.0 + Life * FMath::Min(14.,Roof*.4);
				const double XCm = (Obs.X + FMath::Sin(Angle) * SpreadM) * FTheWavesTsunamiMath::MetersToCm;
				const double YCm = (Obs.Y - FMath::Cos(Angle) * SpreadM * 0.85) * FTheWavesTsunamiMath::MetersToCm;
				const double ZCm = ObsSample.GetElevationUECm() + 85.0 + LifeEnv * (360.0 + Seed * 260.0) * ImpactStrength;

				const float HeightScale = static_cast<float>((14.0 + Seed * 11.0) * LifeEnv * FMath::Min(1.,Roof/24.) * ImpactStrength);
				const float WidthScale = static_cast<float>((20.0 + Seed2 * 13.0) * LifeEnv * FMath::Min(1.,Roof/24.) * ImpactStrength);
				const FRotator Rot(86.0f, 90.0f + static_cast<float>((Seed - 0.5) * 44.0), 0.0f);
				Transforms[i] = FTransform(Rot, FVector(XCm, YCm, ZCm), FVector(HeightScale, WidthScale, 1.0f));
			}
		}
	}

	BreakingSprayInstances->BatchUpdateInstancesTransforms(0, Transforms, true, true, true);
}
