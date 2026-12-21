#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "Simulation/TheWavesTsunamiMath.h"
#include "TheWavesSimulationSubsystem.generated.h"

UENUM(BlueprintType)
enum class ETheWavesPerspective : uint8
{
	Apartment = 0 UMETA(DisplayName = "The Apartment"),
	Rooftop   = 1 UMETA(DisplayName = "The Rooftop"),
	Ship      = 2 UMETA(DisplayName = "The Tall Ship")
};

UENUM(BlueprintType)
enum class ETheWavesWeatherMode : uint8
{
	Clear  = 0 UMETA(DisplayName = "Clear"),
	Rainy  = 1 UMETA(DisplayName = "Rainy"),
	Windy  = 2 UMETA(DisplayName = "Windy"),
	Severe = 3 UMETA(DisplayName = "Severe")
};

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FOnTheWavesPerspectiveChanged, ETheWavesPerspective, NewPerspective);
DECLARE_DYNAMIC_MULTICAST_DELEGATE(FOnTheWavesSimulationEvent);

/**
 * Shared authoritative simulation clock, tsunami state, weather state, and perspective manager.
 * Guarantees perspective switching NEVER resets SimTime or tsunami progression.
 */
UCLASS()
class THEWAVES_API UTheWavesSimulationSubsystem : public UTickableWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Tick(float DeltaTime) override;
	virtual TStatId GetStatId() const override;
	virtual bool IsTickableInEditor() const override { return true; }

	// --- Shared World State ---

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Simulation")
	double SimTime = 0.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Simulation")
	bool bPaused = false;

	bool bConfiguring = false;
	int32 TriggerDelay = 0;
	float WaterClarity = .52f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Simulation")
	float TimeScale = 1.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Simulation")
	bool bEventTriggered = false;

	/** Time of day in 24h hours (default 18.0 = 18:00 moody coastal dusk). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	float TimeOfDayHours = 18.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	ETheWavesWeatherMode WeatherMode = ETheWavesWeatherMode::Rainy;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	float RainIntensity = 0.38f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	float WindStrength = 0.68f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	float CloudCoverage = 0.91f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	float SkyClarity = 0.65f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Atmosphere")
	float LightningFlash = 0.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Audio")
	bool bSirenEnabled = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Perspective")
	ETheWavesPerspective ActivePerspective = ETheWavesPerspective::Apartment;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Simulation")
	FTheWavesTsunamiParams TsunamiParams;

	/** Rooftop brief crest submersion state (driven by UpdateObserverState). */
	UPROPERTY(BlueprintReadOnly, Category = "Observer")
	bool bRooftopObserverSubmerged = false;

	UPROPERTY(BlueprintReadOnly, Category = "Observer")
	float RooftopSubmersionDepthMeters = 0.0f;

	UPROPERTY(BlueprintReadOnly, Category = "Observer")
	float RooftopEmergeWetness = 0.0f;

	/** Water elevation outside the Apartment glazing (metres). */
	UPROPERTY(BlueprintReadOnly, Category = "Observer")
	float ApartmentGlassWaterLevelMeters = 0.0f;

	/** Scalability preset index: 0 = Low, 1 = High, 2 = Ultra. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Graphics")
	int32 ScalabilityTier = 1;

	UPROPERTY(BlueprintAssignable, Category = "Events")
	FOnTheWavesPerspectiveChanged OnPerspectiveChanged;

	UPROPERTY(BlueprintAssignable, Category = "Events")
	FOnTheWavesSimulationEvent OnTsunamiTriggered;

	UPROPERTY(BlueprintAssignable, Category = "Events")
	FOnTheWavesSimulationEvent OnSimulationReset;

	// --- Controls ---

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	void TriggerTsunami();

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	void ResetSimulation();

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	void TogglePause();

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	void SetPaused(bool bInPaused);

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	void SetTimeScale(float NewScale);

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	void StepTimeScale(int32 Direction);

	/** Switch active perspective WITHOUT resetting SimTime or tsunami state. */
	UFUNCTION(BlueprintCallable, Category = "Perspective")
	void SetPerspective(ETheWavesPerspective NewPerspective);

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void CycleWeatherMode();

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void SetWeatherMode(ETheWavesWeatherMode NewMode);

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void CycleTimeOfDay();

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void SetTimeOfDayHours(float Hours);

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void SetRainIntensity(float Value);

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void SetWindStrength(float Value);

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	void SetSkyClarity(float Value);

	UFUNCTION(BlueprintCallable, Category = "Audio")
	void ToggleSiren();

	UFUNCTION(BlueprintCallable, Category = "Audio")
	void SetSirenEnabled(bool bEnabled);

	UFUNCTION(BlueprintCallable, Category = "Graphics")
	void CycleScalabilityTier();

	UFUNCTION(BlueprintCallable, Category = "Graphics")
	void SetScalabilityTier(int32 Tier);

	// --- Queries (for Water, Ship, Traffic, Weather, HUD, and Python scripts) ---

	UFUNCTION(BlueprintCallable, Category = "Water")
	FTheWavesWaveSample SampleWaterAtWorldLocation(const FVector& UEWorldPos) const;

	UFUNCTION(BlueprintCallable, Category = "Water")
	float GetWaveElevationMetersAtUE(const FVector& UEWorldPos) const;

	UFUNCTION(BlueprintCallable, Category = "Water")
	float GetWaveElevationUECmAtUE(const FVector& UEWorldPos) const;

	UFUNCTION(BlueprintCallable, Category = "Simulation")
	FString GetCurrentPhaseString() const;

	UFUNCTION(BlueprintCallable, Category = "Perspective")
	FString GetPerspectiveDisplayName() const;

	UFUNCTION(BlueprintCallable, Category = "Atmosphere")
	FString GetWeatherDisplayName() const;

	UFUNCTION(BlueprintCallable, Category = "Graphics")
	FString GetScalabilityDisplayName() const;

	/** Current UE5 Y coordinate (cm) of the primary tsunami crest front. */
	UFUNCTION(BlueprintCallable, Category = "Water")
	double GetCrestFrontUEY() const;

	UFUNCTION(BlueprintCallable, Category = "Perspective")
	FVector GetPerspectiveSpawnLocationUE(ETheWavesPerspective Perspective) const;

	UFUNCTION(BlueprintCallable, Category = "Perspective")
	FRotator GetPerspectiveSpawnRotationUE(ETheWavesPerspective Perspective) const;

	/** Called by PlayerController/Character each tick with eye position in UE cm. */
	UFUNCTION(BlueprintCallable, Category = "Observer")
	void UpdateObserverState(const FVector& EyeWorldLocationUE);

private:
	float LightningCooldown = 4.5f;
};
