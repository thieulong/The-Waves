#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "TheWavesTrafficManager.generated.h"

class UInstancedStaticMeshComponent;

USTRUCT()
struct FTheWavesVehicleState
{
	GENERATED_BODY()

	int32 PoolIndex = 0;       // 0 = Sedan, 1 = SUV, 2 = Van
	int32 InstanceIndex = -1;
	int32 LaneIndex = 0;
	double InitialLaneX = 18.0;
	double InitialLaneZ = 0.0;
	double DirectionZ = 1.0;   // +1 southbound, -1 northbound
	double SpeedMetersPerSec = 14.0;

	// Live world position in Godot metres (X, Y_up, Z)
	FVector PosMeters = FVector::ZeroVector;
	FVector VelMeters = FVector::ZeroVector;
	FRotator RotDeg = FRotator::ZeroRotator;
	bool bHalted = false;
	bool bSwept = false;
	float YawSpinDegPerSec = 0.0f;
	float RollSpinDegPerSec = 0.0f;
};

/**
 * Instanced coastal highway traffic manager.
 * Drives Sedan, SUV, and Van ISM pools along the 4-lane coastal avenue,
 * halting vehicles as floodwater rises and sweeping/floating them when surge depth exceeds 0.85 m.
 * Automatically restores all vehicles on SimulationReset.
 */
UCLASS(Blueprintable)
class THEWAVES_API ATheWavesTrafficManager : public AActor
{
	GENERATED_BODY()

public:
	ATheWavesTrafficManager();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Traffic")
	TObjectPtr<USceneComponent> TrafficRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Traffic")
	TObjectPtr<UInstancedStaticMeshComponent> SedanISM;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Traffic")
	TObjectPtr<UInstancedStaticMeshComponent> SuvISM;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Traffic")
	TObjectPtr<UInstancedStaticMeshComponent> VanISM;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Traffic", meta = (ClampMin = "1", ClampMax = "20"))
	int32 VehiclesPerLane = 7;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Traffic")
	double RoadElevationMeters = 2.65;

	UFUNCTION(BlueprintCallable, Category = "Traffic")
	void EnsureVehicleMaterials();

	UFUNCTION(BlueprintCallable, Category = "Traffic")
	void RebuildTraffic();

	UFUNCTION(BlueprintCallable, Category = "Traffic")
	void ResetTraffic();

private:
	TArray<FTheWavesVehicleState> Vehicles;
	double LastSimTime = 0.0;

	UInstancedStaticMeshComponent* GetPoolISM(int32 PoolIndex) const;
	FTransform ComputeVehicleTransformUE(const FTheWavesVehicleState& V) const;

	UFUNCTION()
	void HandleSimulationReset();
};
