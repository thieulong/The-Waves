#include "Traffic/TheWavesTrafficManager.h"
#include "Traffic/DistrictRoad.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "Simulation/TheWavesSimulationSubsystem.h"
#include "Simulation/TheWavesTsunamiMath.h"
#include "TheWaves.h"

ATheWavesTrafficManager::ATheWavesTrafficManager()
{
	PrimaryActorTick.bCanEverTick = true;

	TrafficRoot = CreateDefaultSubobject<USceneComponent>(TEXT("TrafficRoot"));
	RootComponent = TrafficRoot;

	SedanISM = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("SedanISM"));
	SedanISM->SetupAttachment(TrafficRoot);
	SedanISM->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	SedanISM->SetCastShadow(true);

	SuvISM = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("SuvISM"));
	SuvISM->SetupAttachment(TrafficRoot);
	SuvISM->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	SuvISM->SetCastShadow(true);

	VanISM = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("VanISM"));
	VanISM->SetupAttachment(TrafficRoot);
	VanISM->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	VanISM->SetCastShadow(true);
}

void ATheWavesTrafficManager::BeginPlay()
{
	Super::BeginPlay();

	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->OnSimulationReset.AddDynamic(this, &ATheWavesTrafficManager::HandleSimulationReset);
		LastSimTime = Sim->SimTime;
	}

	EnsureVehicleMaterials();
	RebuildTraffic();
}

void ATheWavesTrafficManager::EnsureVehicleMaterials()
{
	auto LoadMat = [](const TCHAR* PrimaryPath, const TCHAR* FallbackPath = nullptr) -> UMaterialInterface*
	{
		UMaterialInterface* Mat = LoadObject<UMaterialInterface>(nullptr, PrimaryPath);
		if (!Mat && FallbackPath)
		{
			Mat = LoadObject<UMaterialInterface>(nullptr, FallbackPath);
		}
		return Mat;
	};

	// Ensure vehicle static meshes are populated if not already assigned on the level actor
	if (!SedanISM->GetStaticMesh())
	{
		if (UStaticMesh* Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Game/Assets/Vehicles/SM_Vehicle_Sedan/SM_Vehicle_Sedan.SM_Vehicle_Sedan")))
		{
			SedanISM->SetStaticMesh(Mesh);
		}
	}
	if (!SuvISM->GetStaticMesh())
	{
		if (UStaticMesh* Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Game/Assets/Vehicles/SM_Vehicle_SUV/SM_Vehicle_SUV.SM_Vehicle_SUV")))
		{
			SuvISM->SetStaticMesh(Mesh);
		}
	}
	if (!VanISM->GetStaticMesh())
	{
		if (UStaticMesh* Mesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Game/Assets/Vehicles/SM_Vehicle_DeliveryVan/SM_Vehicle_DeliveryVan.SM_Vehicle_DeliveryVan")))
		{
			VanISM->SetStaticMesh(Mesh);
		}
	}

	UMaterialInterface* PaintSilver = LoadMat(TEXT("/Game/Materials/MI_CarPaint_Silver.MI_CarPaint_Silver"), TEXT("/Game/Materials/MI_CarPaint_Red.MI_CarPaint_Red"));
	UMaterialInterface* PaintNavy   = LoadMat(TEXT("/Game/Materials/MI_CarPaint_Navy.MI_CarPaint_Navy"), TEXT("/Game/Materials/MI_CarPaint_Red.MI_CarPaint_Red"));
	UMaterialInterface* PaintWhite  = LoadMat(TEXT("/Game/Materials/MI_CarPaint_White.MI_CarPaint_White"), TEXT("/Game/Materials/MI_CarPaint_Silver.MI_CarPaint_Silver"));
	UMaterialInterface* MatGlass    = LoadMat(TEXT("/Game/Materials/MI_VehicleGlass.MI_VehicleGlass"), TEXT("/Game/Materials/MI_CurtainWallGlass.MI_CurtainWallGlass"));
	UMaterialInterface* MatTrim     = LoadMat(TEXT("/Game/Materials/MI_VehicleTrim.MI_VehicleTrim"), TEXT("/Game/Materials/MI_DarkMetalMullion.MI_DarkMetalMullion"));
	UMaterialInterface* MatTire     = LoadMat(TEXT("/Game/Materials/MI_TireRubber.MI_TireRubber"), TEXT("/Game/Materials/MI_DarkMetalMullion.MI_DarkMetalMullion"));
	UMaterialInterface* MatAlloy    = LoadMat(TEXT("/Game/Materials/MI_WheelAlloy.MI_WheelAlloy"), TEXT("/Game/Materials/MI_CarPaint_Silver.MI_CarPaint_Silver"));
	UMaterialInterface* MatHead     = LoadMat(TEXT("/Game/Materials/MI_HeadlightEmissive.MI_HeadlightEmissive"));
	UMaterialInterface* MatTail     = LoadMat(TEXT("/Game/Materials/MI_TaillightEmissive.MI_TaillightEmissive"));

	auto BindPoolMaterials = [&](UInstancedStaticMeshComponent* ISM, UMaterialInterface* BodyPaint, const TCHAR* PoolName)
	{
		if (!ISM || !ISM->GetStaticMesh())
		{
			return;
		}
		const TArray<FStaticMaterial>& Slots = ISM->GetStaticMesh()->GetStaticMaterials();
		int32 BoundCount = 0;
		for (int32 SlotIdx = 0; SlotIdx < Slots.Num(); ++SlotIdx)
		{
			FString SlotName = Slots[SlotIdx].MaterialSlotName.ToString();
			if (const UMaterialInterface* OriginalMaterial = Slots[SlotIdx].MaterialInterface)
			{
				// Interchange slot labels can change during cook. Keep the source material name as a fallback.
				SlotName += TEXT("_") + OriginalMaterial->GetName();
			}
			UMaterialInterface* Chosen = nullptr;
			if (SlotName.Contains(TEXT("Headlight"), ESearchCase::IgnoreCase))
			{
				Chosen = MatHead;
			}
			else if (SlotName.Contains(TEXT("Taillight"), ESearchCase::IgnoreCase))
			{
				Chosen = MatTail;
			}
			else if (SlotName.Contains(TEXT("Glass"), ESearchCase::IgnoreCase))
			{
				Chosen = MatGlass;
			}
			else if (SlotName.Contains(TEXT("Tire"), ESearchCase::IgnoreCase))
			{
				Chosen = MatTire;
			}
			else if (SlotName.Contains(TEXT("Alloy"), ESearchCase::IgnoreCase) || SlotName.Contains(TEXT("Wheel"), ESearchCase::IgnoreCase))
			{
				Chosen = MatAlloy;
			}
			else if (SlotName.Contains(TEXT("Trim"), ESearchCase::IgnoreCase))
			{
				Chosen = MatTrim;
			}
			else if (SlotName.Contains(TEXT("Paint"), ESearchCase::IgnoreCase) || SlotName.Contains(TEXT("Body"), ESearchCase::IgnoreCase))
			{
				Chosen = BodyPaint;
			}

			if (Chosen)
			{
				ISM->SetMaterial(SlotIdx, Chosen);
				++BoundCount;
			}
		}
		UE_LOG(LogTheWaves, Log, TEXT("[Traffic] %s bound %d/%d ISM-safe material slots."), PoolName, BoundCount, Slots.Num());
	};

	BindPoolMaterials(SedanISM, PaintSilver, TEXT("SedanISM"));
	BindPoolMaterials(SuvISM, PaintNavy, TEXT("SuvISM"));
	BindPoolMaterials(VanISM, PaintWhite, TEXT("VanISM"));
}

void ATheWavesTrafficManager::HandleSimulationReset()
{
	ResetTraffic();
}

UInstancedStaticMeshComponent* ATheWavesTrafficManager::GetPoolISM(int32 PoolIndex) const
{
	switch (PoolIndex)
	{
	case 1:  return SuvISM;
	case 2:  return VanISM;
	default: return SedanISM;
	}
}

FTransform ATheWavesTrafficManager::ComputeVehicleTransformUE(const FTheWavesVehicleState& V) const
{
	const FVector LocUE = FTheWavesTsunamiMath::GodotMetersToUE(V.PosMeters);
	return FTransform(V.RotDeg, LocUE, FVector::OneVector);
}

void ATheWavesTrafficManager::RebuildTraffic()
{
	SedanISM->ClearInstances();
	SuvISM->ClearInstances();
	VanISM->ClearInstances();
	Vehicles.Empty();

	// 4 highway lanes centered on CoastalLayout::HighwayX = 18.0 m
	static constexpr double LaneOffsets[4] = { -7.5, -3.8, 3.8, 7.5 };
	static constexpr double LaneDirs[4]    = { -1.0, -1.0, 1.0, 1.0 }; // -1 northbound (toward coast), +1 southbound
	static constexpr double LaneSpeeds[4]  = { 15.5, 19.0, 18.0, 14.5 };

	const double HighwayMinZ = FTheWavesTsunamiMath::HighwayStart;
	const double HighwayMaxZ = FTheWavesTsunamiMath::HighwayEnd;
	const double HighwayLen = HighwayMaxZ - HighwayMinZ;

	FRandomStream Rng(4207);

	for (int32 Lane = 0; Lane < 4; ++Lane)
	{
		const double LaneX = FTheWavesTsunamiMath::HighwayX + LaneOffsets[Lane];
		const double Spacing = HighwayLen / static_cast<double>(FMath::Max(1, VehiclesPerLane));

		for (int32 i = 0; i < VehiclesPerLane; ++i)
		{
			FTheWavesVehicleState V;
			V.LaneIndex = Lane;
			V.PoolIndex = (i + Lane) % 3;
			V.InitialLaneX = LaneX;
			V.InitialLaneZ = HighwayMinZ + (static_cast<double>(i) + Rng.FRandRange(0.15f, 0.85f)) * Spacing;
			V.DirectionZ = LaneDirs[Lane];
			V.SpeedMetersPerSec = LaneSpeeds[Lane] * Rng.FRandRange(0.88f, 1.12f);
			V.PosMeters = FVector(V.InitialLaneX, RoadElevationMeters, V.InitialLaneZ);
			V.VelMeters = FVector::ZeroVector;
			// Vehicle mesh forward assumed +Y in UE (southbound = 0 deg, northbound = 180 deg)
			V.RotDeg = FRotator(0.0f, V.DirectionZ > 0.0 ? 90.0f : -90.0f, 0.0f);
			V.bHalted = false;
			V.bSwept = false;
			V.YawSpinDegPerSec = Rng.FRandRange(-28.0f, 28.0f);
			V.RollSpinDegPerSec = Rng.FRandRange(-18.0f, 18.0f);

			if (UInstancedStaticMeshComponent* ISM = GetPoolISM(V.PoolIndex))
			{
				V.InstanceIndex = ISM->AddInstance(ComputeVehicleTransformUE(V), true);
			}
			Vehicles.Add(V);
		}
	}
    // Negative lane IDs denote parked vehicles. Keep them in the existing
    // instance pools so they use the same surge transport and reset logic.
    for(int Road=0;Road<4;++Road)
    {
        for(double Y:{-135.,-111.,-71.,-62.,-50.,-26.,-8.,28.})
        {
            int Side=Rng.RandRange(0,1)?1:-1;
            FVector Pos=DistrictRoad::Centre(Road,Y)+DistrictRoad::Right(Road,Y)*Side*2.91;
            FTheWavesVehicleState Car;
            Car.LaneIndex=-1-Road;
            Car.PoolIndex=Rng.RandRange(0,2);
            if(Y==-50.) Car.PoolIndex=0;
            Car.InitialLaneX=Pos.X;
            Car.InitialLaneZ=Pos.Y;
            Car.DirectionZ=Side;
            Car.SpeedMetersPerSec=0.;
            Car.PosMeters=FVector(Pos.X,Pos.Z,Pos.Y);
            Car.RotDeg=FRotator(0.,DistrictRoad::Right(Road,Pos.Y).Rotation().Yaw+90.*Side,0.);
            Car.bHalted=true;
            Car.YawSpinDegPerSec=Rng.FRandRange(-32.f,32.f);
            Car.RollSpinDegPerSec=Rng.FRandRange(-15.f,15.f);
            Car.InstanceIndex=GetPoolISM(Car.PoolIndex)->AddInstance(ComputeVehicleTransformUE(Car),true);
            Vehicles.Add(Car);
        }
    }

}

void ATheWavesTrafficManager::ResetTraffic()
{
	LastSimTime = 0.0;
	for (FTheWavesVehicleState& V : Vehicles)
	{
		V.PosMeters = FVector(V.InitialLaneX, V.LaneIndex<0 ? DistrictRoad::Grade : RoadElevationMeters, V.InitialLaneZ);
		V.VelMeters = FVector::ZeroVector;
		V.RotDeg = FRotator(0.0f, V.DirectionZ > 0.0 ? 90.0f : -90.0f, 0.0f);
		V.bHalted = V.LaneIndex<0;
        if(V.bHalted) V.RotDeg.Yaw+=DistrictRoad::Right(-1-V.LaneIndex,V.InitialLaneZ).Rotation().Yaw;
        V.bSwept = false;

		if (UInstancedStaticMeshComponent* ISM = GetPoolISM(V.PoolIndex))
		{
			if (V.InstanceIndex >= 0)
			{
				ISM->UpdateInstanceTransform(V.InstanceIndex, ComputeVehicleTransformUE(V), true, false, true);
			}
		}
	}
	SedanISM->MarkRenderStateDirty();
	SuvISM->MarkRenderStateDirty();
	VanISM->MarkRenderStateDirty();
}

void ATheWavesTrafficManager::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim)
	{
		return;
	}

	const double SimNow = Sim->SimTime;
	// A review seek can rewind the clock without broadcasting SimulationReset.
    if(SimNow < LastSimTime)
    {
        ResetTraffic();
        LastSimTime=SimNow;
        return;
    }
    const double SimDt = FMath::Clamp(SimNow - LastSimTime, 0.0, 0.5);
	LastSimTime = SimNow;

	if (SimDt <= 0.0 || Vehicles.Num() == 0)
	{
		return;
	}

	const double MinZ = FTheWavesTsunamiMath::HighwayStart;
	const double MaxZ = FTheWavesTsunamiMath::HighwayEnd;
	const double SpanZ = MaxZ - MinZ;

	for (FTheWavesVehicleState& V : Vehicles)
	{
		if (!Sim->TsunamiParams.bActive && V.LaneIndex<0) continue;
        const FTheWavesWaveSample Sample = FTheWavesTsunamiMath::SampleOceanMeters(
			FVector2D(V.PosMeters.X, V.PosMeters.Z), SimNow, Sim->TsunamiParams);
		const double Ground=V.LaneIndex<0 ? DistrictRoad::Grade : RoadElevationMeters;
        const double FloodDepth = Sample.ElevationMeters - Ground;
        if(V.LaneIndex<0 && !V.bSwept && FloodDepth<=.85) continue;

		if (!V.bSwept)
		{
			if (FloodDepth > 0.85)
			{
				V.bHalted = true;
				V.bSwept = true;
                if(V.LaneIndex<0 && FParse::Param(FCommandLine::Get(),TEXT("WaterBench")))
                    UE_LOG(LogTheWaves,Display,TEXT("Parked pickup at %.2f depth %.2f"),SimNow,FloodDepth);
			}
			else if (FloodDepth > 0.35)
			{
				V.bHalted = true;
			}
			else if (!V.bHalted)
			{
				V.PosMeters.Z += V.DirectionZ * V.SpeedMetersPerSec * SimDt;
				if (V.PosMeters.Z > MaxZ) V.PosMeters.Z -= SpanZ;
				if (V.PosMeters.Z < MinZ) V.PosMeters.Z += SpanZ;
				V.PosMeters.Y = RoadElevationMeters;
			}
		}

		if (V.bSwept)
		{
			// Float and drift with tsunami horizontal transport
			const double TargetY = FMath::Max(Ground, Sample.ElevationMeters - 0.35);
			V.PosMeters.Y = FMath::Lerp(V.PosMeters.Y, TargetY, FMath::Clamp(SimDt * 3.5, 0.0, 1.0));

			if (FloodDepth > 0.45)
			{
				const FVector2D TargetVel = Sample.HorizontalFlow * 0.62;
				V.VelMeters.X = FMath::Lerp(V.VelMeters.X, TargetVel.X, FMath::Clamp(SimDt * 2.0, 0.0, 1.0));
				V.VelMeters.Z = FMath::Lerp(V.VelMeters.Z, TargetVel.Y, FMath::Clamp(SimDt * 2.0, 0.0, 1.0));
				V.PosMeters.X += V.VelMeters.X * SimDt;
				V.PosMeters.Z += V.VelMeters.Z * SimDt;

				V.RotDeg.Yaw += V.YawSpinDegPerSec * static_cast<float>(SimDt);
				V.RotDeg.Roll = FMath::Clamp(
					V.RotDeg.Roll + V.RollSpinDegPerSec * static_cast<float>(SimDt), -35.0f, 35.0f);
				V.RotDeg.Pitch = FMath::Clamp(
					static_cast<float>(FMath::RadiansToDegrees(FMath::Atan2(Sample.GradZ, 1.0))) * 0.7f, -25.0f, 25.0f);
			}
			else
			{
				// Settle back onto road/ground during recession
				V.VelMeters *= FMath::Max(0.0, 1.0 - SimDt * 3.0);
			}
		}

		if (UInstancedStaticMeshComponent* ISM = GetPoolISM(V.PoolIndex))
		{
			if (V.InstanceIndex >= 0)
			{
				ISM->UpdateInstanceTransform(V.InstanceIndex, ComputeVehicleTransformUE(V), true, false, true);
			}
		}
	}

	SedanISM->MarkRenderStateDirty();
	SuvISM->MarkRenderStateDirty();
	VanISM->MarkRenderStateDirty();
}
