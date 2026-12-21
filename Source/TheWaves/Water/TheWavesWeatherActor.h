#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "TheWavesWeatherActor.generated.h"

class UDirectionalLightComponent;
class USkyAtmosphereComponent;
class UVolumetricCloudComponent;
class UExponentialHeightFogComponent;
class USkyLightComponent;
class UPostProcessComponent;
class UStaticMeshComponent;
class UMaterialInterface;
class UMaterialParameterCollection;
class UTheWavesSimulationSubsystem;

/**
 * Dynamic atmosphere, storm sky, volumetric cloud, fog, rain curtain, lightning, and
 * underwater Beer-Lambert post-process controller for The Waves (UE 5.9).
 */
UCLASS(Blueprintable)
class THEWAVES_API ATheWavesWeatherActor : public AActor
{
	GENERATED_BODY()

public:
	ATheWavesWeatherActor();

	virtual void OnConstruction(const FTransform& Transform) override;
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;
	virtual bool ShouldTickIfViewportsOnly() const override { return true; }

	/** Synchronously applies current TimeOfDayHours, WeatherMode, LightningFlash, and Rooftop submersion. */
	UFUNCTION(BlueprintCallable, Category = "TheWaves|Weather")
	void ForceUpdateWeather();

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<USceneComponent> Root;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<UDirectionalLightComponent> SunLight;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<USkyAtmosphereComponent> SkyAtmosphere;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<UVolumetricCloudComponent> VolumetricCloud;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<UExponentialHeightFogComponent> HeightFog;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<USkyLightComponent> SkyLight;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<UPostProcessComponent> PostProcess;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "TheWaves|Weather")
	TObjectPtr<UStaticMeshComponent> RainCurtainMesh;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Weather")
	TObjectPtr<UMaterialInterface> RainSheetMaterial;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "TheWaves|Weather")
	TObjectPtr<UMaterialParameterCollection> WaterMPC;

private:
	void EnsureAssetsLoaded();
	void UpdateLightingAndSky(const UTheWavesSimulationSubsystem* Sim);
	void UpdatePostProcess(const UTheWavesSimulationSubsystem* Sim);
	void UpdateRainCurtain(const UTheWavesSimulationSubsystem* Sim);
};
