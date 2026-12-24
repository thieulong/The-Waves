#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Water/UrbanBreaker.h"
#include "TheWavesOceanActor.generated.h"

class UProceduralMeshComponent;
class UInstancedStaticMeshComponent;
class UMaterialInterface;
class UMaterialParameterCollection;
class UTheWavesSimulationSubsystem;

/**
 * Dynamic photorealistic ocean & tsunami surface actor for The Waves (UE 5.9).
 *
 * Maintains a seamless, focus-clustered multi-zone LOD grid covering the open coastal ocean,
 * curved river bend, coastal highway, and flooded city streets. Evaluates FTheWavesTsunamiMath
 * in parallel each tick, computes displaced vertices, analytical/finite-difference normals,
 * vertex color channels (R=foam, G=crest_translucency, B=urban_turbidity, A=wet_runup),
 * omits triangles inside the dry Apartment interior, drives MPC_TheWavesWater, and updates
 * GPU-instanced breaking-crest sea-spray curtains.
 */
UCLASS(Blueprintable)
class THEWAVES_API ATheWavesOceanActor : public AActor
{
	GENERATED_BODY()

public:
	ATheWavesOceanActor();

	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;
	virtual bool ShouldTickIfViewportsOnly() const override { return true; }

	/** Synchronously rebuilds/updates ocean mesh, MPC_TheWavesWater, and breaking spray. */
	UFUNCTION(BlueprintCallable, Category = "TheWaves|Water")
	void ForceUpdateOcean();

	/** Grid resolution along X (East-West). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Water", meta = (ClampMin = "32", ClampMax = "256"))
	int32 GridCountX = 432;

	/** Grid resolution along Y (Ocean-Inland). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Water", meta = (ClampMin = "32", ClampMax = "256"))
	int32 GridCountY = 272;

	/** Number of instanced billowing spray cards riding the advancing tsunami crest & skyscraper impacts. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Water", meta = (ClampMin = "0", ClampMax = "256"))
	int32 SprayCardCount = 128;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Water")
	TObjectPtr<UProceduralMeshComponent> OceanMesh;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Water")
	TObjectPtr<UInstancedStaticMeshComponent> BreakingSprayInstances;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Water")
	TObjectPtr<UMaterialInterface> OceanMaterial;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Water")
	TObjectPtr<UMaterialInterface> BreakingSprayMaterial;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Water")
	TObjectPtr<UMaterialParameterCollection> WaterMPC;

private:
	TWeakObjectPtr<class ATheWavesTallShipActor> Vessel;
	void EnsureAssetsLoaded();
	void BuildBaseGrid();
	void UpdateOceanGeometry(const UTheWavesSimulationSubsystem* Sim);
	void UpdateMaterialParameters(const UTheWavesSimulationSubsystem* Sim);
	void UpdateBreakingSpray(const UTheWavesSimulationSubsystem* Sim);

	/** Non-uniform coordinate mapping: dense in city/river/coast, stretching smoothly to horizon. */
	static double MapGridCoordX(double U);
	/** Dynamic front-following Y mapping: clusters 45% of rows tightly (1.5-3.0m) around CrestFrontYM. */
	static double MapDynamicGridCoordY(double V, double CrestFrontYM, bool bEventActive);

	bool bGridInitialized = false;
	uint64 LastExcludedQuadHash = 0;
	float LatchedFloodWetness = 0.0f;
	FUrbanBreaker Breaker;
    UPROPERTY(Transient)
    TObjectPtr<UInstancedStaticMeshComponent> Cargo;
    TArray<FVector2D> CargoPositions;
    double CargoClock=-1.;
	TArray<double> BaseXCm;
	TArray<double> RowYCm;
	TArray<FVector> Vertices;
	TArray<int32> Triangles;
	TArray<FVector> Normals;
	TArray<FVector2D> UVs;
	TArray<FLinearColor> VertexColors;
};
