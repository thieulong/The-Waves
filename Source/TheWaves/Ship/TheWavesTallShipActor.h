#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "TheWavesTallShipActor.generated.h"

class UBoxComponent;
class UStaticMeshComponent;

/**
 * Walkable Tall Ship actor berthed in the curved coastal river bend.
 * Implements 4-point damped C++ buoyancy (heave, pitch, roll), mooring spring constraints,
 * and exposes per-frame delta transform so the first-person observer moves smoothly with the deck.
 */
UCLASS(Blueprintable)
class THEWAVES_API ATheWavesTallShipActor : public AActor
{
	GENERATED_BODY()

public:
	ATheWavesTallShipActor();

	virtual void CalcCamera(float DeltaTime, FMinimalViewInfo& View) override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ship")
	TObjectPtr<USceneComponent> ShipRoot;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ship")
	TObjectPtr<UStaticMeshComponent> HullMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ship")
	TObjectPtr<UBoxComponent> WalkableDeckCollider;

	/** Berth center in Godot metres (default: CoastalLayout.SHIP_CENTER = (-293, -510)). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ship|Buoyancy")
	FVector2D BerthCenterMeters = FVector2D(-293.0, -510.0);

	/** Hull yaw in radians (default: CoastalLayout.SHIP_YAW = -0.27). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ship|Buoyancy")
	double BaseYawRad = -0.27;

	/** Freeboard offset in metres (default: ShipObservation.FREEBOARD = 4.63). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ship|Buoyancy")
	double FreeboardMeters = 4.63;

	/** Mooring spring stiffness (N/kg equivalent) resisting horizontal surge drift. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ship|Buoyancy")
	double MooringStiffness = 2.4;

	/** Mooring damping coefficient. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ship|Buoyancy")
	double MooringDamping = 1.8;

	/** Maximum horizontal mooring excursion in metres. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ship|Buoyancy")
	double MaxMooringExcursionMeters = 3.2;

	// Live telemetry readable by Water/VFX/HUD
	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float LocalWaterElevationMeters = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float VerticalLiftSpeedMetersPerSec = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float CurrentPitchRad = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float CurrentRollRad = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float DeckWashIntensity = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float DeckWetness = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	FVector2D HullImpact = FVector2D::ZeroVector;

	/** Per-frame world transform delta applied once to the observer when standing on the ship. */
	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	FTransform LastFrameDeltaTransform = FTransform::Identity;

	/** Per-frame origin translation delta (cm) and yaw delta (deg) for unambiguous deck carry. */
	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	FVector LastFrameDeltaLocation = FVector::ZeroVector;

	UPROPERTY(BlueprintReadOnly, Category = "Ship|Telemetry")
	float LastFrameDeltaYawDeg = 0.0f;

	/** Computes the exact world-space displacement of a point carried by the ship during the last tick. */
	UFUNCTION(BlueprintCallable, Category = "Ship")
	FVector ComputeCarriedWorldDelta(const FVector& WorldPos) const;

	UFUNCTION(BlueprintCallable, Category = "Ship")
	FTransform GetDeckSpawnTransformUE() const;

	UFUNCTION(BlueprintCallable, Category = "Ship")
	void SyncShipMotion(float DeltaTime);

private:
	void BuildUpperRig();
	double SampleDampedHeight(const FVector2D& SampleMeters, double Seconds) const;

	FTransform LastFrameOldTransform = FTransform::Identity;
	FTransform LastFrameNewTransform = FTransform::Identity;
	bool bHasValidFrameDelta = false;

	FVector2D MooringOffsetMeters = FVector2D::ZeroVector;
	FVector2D MooringVelocityMeters = FVector2D::ZeroVector;
	double LastSampledSimTime = -1.0;

	UFUNCTION()
	void HandleSimulationReset();
};
