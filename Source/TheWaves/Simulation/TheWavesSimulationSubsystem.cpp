#include "Simulation/TheWavesSimulationSubsystem.h"
#include "Engine/Engine.h"
#include "HAL/IConsoleManager.h"
#include "GameFramework/GameUserSettings.h"
#include "TheWaves.h"

void UTheWavesSimulationSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	TsunamiParams.ResetToDefaults();
	SimTime = 0.0;
	bPaused = false;
	TimeScale = 1.0f;
	bEventTriggered = false;
	TimeOfDayHours = 18.0f;
	SetWeatherMode(ETheWavesWeatherMode::Rainy);
	ActivePerspective = ETheWavesPerspective::Apartment;
	UE_LOG(LogTheWaves, Log, TEXT("TheWavesSimulationSubsystem initialized (TimeOfDay=%.2f, Weather=Rainy)."), TimeOfDayHours);
}

TStatId UTheWavesSimulationSubsystem::GetStatId() const
{
	RETURN_QUICK_DECLARE_CYCLE_STAT(UTheWavesSimulationSubsystem, STATGROUP_Tickables);
}

void UTheWavesSimulationSubsystem::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	if (bConfiguring) return;

	if (!bPaused)
	{
		SimTime += static_cast<double>(DeltaTime) * static_cast<double>(TimeScale);
		if (!bEventTriggered && TriggerDelay > 0 && SimTime >= TriggerDelay) TriggerTsunami();
		TimeOfDayHours = FMath::Fmod(TimeOfDayHours + DeltaTime * TimeScale / 3600.0f, 24.0f);
	}

	// Severe weather lightning pulse
	if (WeatherMode == ETheWavesWeatherMode::Severe && !bPaused)
	{
		LightningFlash = FMath::Max(0.0f, LightningFlash - DeltaTime * 3.8f);
		LightningCooldown -= DeltaTime * FMath::Max(0.5f, TimeScale * 0.5f);
		if (LightningCooldown <= 0.0f)
		{
			LightningFlash = 1.0f;
			LightningCooldown = FMath::FRandRange(3.5f, 9.5f);
		}
	}
	else
	{
		LightningFlash = FMath::Max(0.0f, LightningFlash - DeltaTime * 4.0f);
	}

	// Track water elevation outside Apartment glazing (at origin XZ = (0, 0))
	const FTheWavesWaveSample AptSample = FTheWavesTsunamiMath::SampleOceanMeters(FVector2D(0.0, 0.0), SimTime, TsunamiParams);
	ApartmentGlassWaterLevelMeters = static_cast<float>(AptSample.ElevationMeters);
}

void UTheWavesSimulationSubsystem::TriggerTsunami()
{
	if (!TsunamiParams.bActive)
	{
		TsunamiParams.StartTime = SimTime;
		TsunamiParams.bActive = true;
		bEventTriggered = true;
		UE_LOG(LogTheWaves, Log, TEXT("Tsunami triggered at SimTime=%.2f s."), SimTime);
		OnTsunamiTriggered.Broadcast();
	}
}

void UTheWavesSimulationSubsystem::ResetSimulation()
{
	TsunamiParams.bActive = false;
	TsunamiParams.StartTime = 0.;
	SimTime = 0.0;
	bPaused = false;
	TimeScale = 1.0f;
	bEventTriggered = false;
	LightningFlash = 0.0f;
	bRooftopObserverSubmerged = false;
	RooftopSubmersionDepthMeters = 0.0f;
	RooftopEmergeWetness = 0.0f;
	ApartmentGlassWaterLevelMeters = 0.0f;
	UE_LOG(LogTheWaves, Log, TEXT("Simulation reset to ordinary ocean."));
	OnSimulationReset.Broadcast();
}

void UTheWavesSimulationSubsystem::TogglePause()
{
	bPaused = !bPaused;
}

void UTheWavesSimulationSubsystem::SetPaused(bool bInPaused)
{
	bPaused = bInPaused;
}

void UTheWavesSimulationSubsystem::SetTimeScale(float NewScale)
{
	TimeScale = FMath::Clamp(NewScale, 0.25f, 16.0f);
}

void UTheWavesSimulationSubsystem::StepTimeScale(int32 Direction)
{
	static constexpr float Scales[4] = { 1.0f, 2.0f, 4.0f, 8.0f };
	int32 BestIdx = 0;
	float BestDiff = BIG_NUMBER;
	for (int32 i = 0; i < 4; ++i)
	{
		const float Diff = FMath::Abs(TimeScale - Scales[i]);
		if (Diff < BestDiff)
		{
			BestDiff = Diff;
			BestIdx = i;
		}
	}
	const int32 NextIdx = FMath::Clamp(BestIdx + (Direction >= 0 ? 1 : -1), 0, 3);
	TimeScale = Scales[NextIdx];
}

void UTheWavesSimulationSubsystem::SetPerspective(ETheWavesPerspective NewPerspective)
{
	if (ActivePerspective != NewPerspective)
	{
		ActivePerspective = NewPerspective;
		bRooftopObserverSubmerged = false;
		RooftopSubmersionDepthMeters = 0.0f;
		RooftopEmergeWetness = 0.0f;
		OnPerspectiveChanged.Broadcast(NewPerspective);
	}
}

void UTheWavesSimulationSubsystem::CycleWeatherMode()
{
	const uint8 Next = (static_cast<uint8>(WeatherMode) + 1) % 4;
	SetWeatherMode(static_cast<ETheWavesWeatherMode>(Next));
}

void UTheWavesSimulationSubsystem::SetWeatherMode(ETheWavesWeatherMode NewMode)
{
	WeatherMode = NewMode;
	switch (WeatherMode)
	{
	case ETheWavesWeatherMode::Clear:
		RainIntensity = 0.0f;
		WindStrength = 0.30f;
		CloudCoverage = 0.35f;
		SkyClarity = 0.90f;
		break;
	case ETheWavesWeatherMode::Rainy:
		RainIntensity = 0.38f;
		WindStrength = 0.68f;
		CloudCoverage = 0.91f;
		SkyClarity = 0.65f;
		break;
	case ETheWavesWeatherMode::Windy:
		RainIntensity = 0.15f;
		WindStrength = 0.88f;
		CloudCoverage = 0.80f;
		SkyClarity = 0.55f;
		break;
	case ETheWavesWeatherMode::Severe:
		RainIntensity = 0.92f;
		WindStrength = 1.0f;
		CloudCoverage = 1.0f;
		SkyClarity = 0.35f;
		break;
	}
}

void UTheWavesSimulationSubsystem::CycleTimeOfDay()
{
	static constexpr float Presets[5] = { 18.2f, 20.5f, 6.2f, 11.5f, 16.5f };
	int32 NextIdx = 0;
	for (int32 i = 0; i < 5; ++i)
	{
		if (FMath::Abs(TimeOfDayHours - Presets[i]) < 0.6f)
		{
			NextIdx = (i + 1) % 5;
			break;
		}
	}
	TimeOfDayHours = Presets[NextIdx];
}

void UTheWavesSimulationSubsystem::SetTimeOfDayHours(float Hours)
{
	const float Clamped = FMath::Clamp(Hours, 0.0f, 24.0f);
	TimeOfDayHours = (Clamped >= 24.0f) ? 0.0f : Clamped;
}

void UTheWavesSimulationSubsystem::SetRainIntensity(float Value)
{
	RainIntensity = FMath::Clamp(Value, 0.0f, 1.0f);
}

void UTheWavesSimulationSubsystem::SetWindStrength(float Value)
{
	WindStrength = FMath::Clamp(Value, 0.0f, 1.0f);
}

void UTheWavesSimulationSubsystem::SetSkyClarity(float Value)
{
	SkyClarity = FMath::Clamp(Value, 0.0f, 1.0f);
}

void UTheWavesSimulationSubsystem::ToggleSiren()
{
	bSirenEnabled = !bSirenEnabled;
}

void UTheWavesSimulationSubsystem::SetSirenEnabled(bool bEnabled)
{
	bSirenEnabled = bEnabled;
}

void UTheWavesSimulationSubsystem::CycleScalabilityTier()
{
	constexpr int32 Next[] = {3, 2, 0, 1};
    SetScalabilityTier(Next[FMath::Clamp(ScalabilityTier,0,3)]);
}

void UTheWavesSimulationSubsystem::SetScalabilityTier(int32 Tier)
{
	ScalabilityTier = FMath::Clamp(Tier, 0, 3);
	if (GEngine)
	{
		if (UGameUserSettings* Settings = GEngine->GetGameUserSettings())
		{
			// 0 -> Low (0, 65% TSR), 1 -> High (2, 75% TSR), 2 -> Epic/Ultra (3, 90% TSR)
			const int32 UELevel = (ScalabilityTier == 0) ? 0 : (ScalabilityTier == 1 ? 2 : 3);
			const float ScreenPct = (ScalabilityTier == 0) ? 65.0f : (ScalabilityTier == 1 ? 75.0f : 90.0f);
			Settings->SetOverallScalabilityLevel(UELevel);
			if (ScalabilityTier==3)
            {
                Settings->SetShadowQuality(0);
                Settings->SetGlobalIlluminationQuality(0);
                Settings->SetReflectionQuality(0);
                Settings->SetPostProcessingQuality(0);
                Settings->SetAntiAliasingQuality(2);
            }
            Settings->SetResolutionScaleValueEx(ScalabilityTier==3 ? 80.0f : ScreenPct);
			Settings->ApplyNonResolutionSettings();
			// Project-level defaults otherwise mask scalability changes on Mac.
			auto SetRender = [](const TCHAR* Name, int32 Value)
			{
				if (auto* Var = IConsoleManager::Get().FindConsoleVariable(Name))
					Var->Set(Value, ECVF_SetByGameOverride);
			};
			const bool Lean = ScalabilityTier == 0 || ScalabilityTier == 3;
			SetRender(TEXT("r.ScreenPercentage"),ScalabilityTier==3 ? 80 : int32(ScreenPct));
			SetRender(TEXT("r.Lumen.DiffuseIndirect.Allow"),Lean ? 0 : 1);
			SetRender(TEXT("r.Lumen.Reflections.Allow"),Lean ? 0 : 1);
			SetRender(TEXT("r.VolumetricCloud"),ScalabilityTier==0 ? 0 : 1);
			SetRender(TEXT("r.VolumetricFog"),ScalabilityTier==0 ? 0 : 1);
			SetRender(TEXT("r.TSR.History.ScreenPercentage"),Lean ? 100 : 150);
			SetRender(TEXT("r.TSR.History.UpdateQuality"),Lean ? 1 : 2);
			SetRender(TEXT("r.VolumetricFog.GridPixelSize"),Lean ? 16 : 8);
			SetRender(TEXT("r.TranslucencyLightingVolume.Dim"),Lean ? 32 : 64);
		}
	}
}

FTheWavesWaveSample UTheWavesSimulationSubsystem::SampleWaterAtWorldLocation(const FVector& UEWorldPos) const
{
	return FTheWavesTsunamiMath::SampleOceanUE(UEWorldPos, SimTime, TsunamiParams);
}

float UTheWavesSimulationSubsystem::GetWaveElevationMetersAtUE(const FVector& UEWorldPos) const
{
	return static_cast<float>(FTheWavesTsunamiMath::SampleOceanUE(UEWorldPos, SimTime, TsunamiParams).ElevationMeters);
}

float UTheWavesSimulationSubsystem::GetWaveElevationUECmAtUE(const FVector& UEWorldPos) const
{
	return static_cast<float>(FTheWavesTsunamiMath::SampleOceanUE(UEWorldPos, SimTime, TsunamiParams).GetElevationUECm());
}

FString UTheWavesSimulationSubsystem::GetCurrentPhaseString() const
{
	FVector2D RefPoint(0.0, 0.0);
	if (ActivePerspective == ETheWavesPerspective::Rooftop)
	{
		RefPoint = FVector2D(FTheWavesTsunamiMath::RooftopSiteX, FTheWavesTsunamiMath::RooftopSiteZ);
	}
	else if (ActivePerspective == ETheWavesPerspective::Ship)
	{
		RefPoint = FVector2D(FTheWavesTsunamiMath::ShipCenterX, FTheWavesTsunamiMath::ShipCenterZ);
	}
	return FTheWavesTsunamiMath::PhaseAt(RefPoint, SimTime, TsunamiParams);
}

FString UTheWavesSimulationSubsystem::GetPerspectiveDisplayName() const
{
	switch (ActivePerspective)
	{
	case ETheWavesPerspective::Apartment: return TEXT("The Apartment");
	case ETheWavesPerspective::Rooftop:   return TEXT("The Rooftop");
	case ETheWavesPerspective::Ship:      return TEXT("The Tall Ship");
	default:                              return TEXT("Unknown");
	}
}

FString UTheWavesSimulationSubsystem::GetWeatherDisplayName() const
{
	switch (WeatherMode)
	{
	case ETheWavesWeatherMode::Clear:  return TEXT("Clear");
	case ETheWavesWeatherMode::Rainy:  return TEXT("Rainy");
	case ETheWavesWeatherMode::Windy:  return TEXT("Windy");
	case ETheWavesWeatherMode::Severe: return TEXT("Severe");
	default:                           return TEXT("Rainy");
	}
}

FString UTheWavesSimulationSubsystem::GetScalabilityDisplayName() const
{
	switch (ScalabilityTier)
	{
	case 0:  return TEXT("Low");
	case 1:  return TEXT("High");
	case 3: return TEXT("Balanced");
    default: return TEXT("Ultra");
	}
}

double UTheWavesSimulationSubsystem::GetCrestFrontUEY() const
{
	if (!TsunamiParams.bActive)
	{
		return -TsunamiParams.StartDistance * FTheWavesTsunamiMath::MetersToCm;
	}
	const double CrestGodotZ = -TsunamiParams.StartDistance + TsunamiParams.Speed * (SimTime - TsunamiParams.StartTime);
	return CrestGodotZ * FTheWavesTsunamiMath::MetersToCm;
}

FVector UTheWavesSimulationSubsystem::GetPerspectiveSpawnLocationUE(ETheWavesPerspective Perspective) const
{
	switch (Perspective)
	{
	case ETheWavesPerspective::Apartment:
		// Floor top at Z = 3300 cm; clean wide-open center spawn (capsule half-height 88 cm -> eye 168 cm)
		return FVector(185.0, -164.0, 3390.0);

	case ETheWavesPerspective::Rooftop:
		// Flat deck top at Z = 3389 cm; clean open center spawn (eye 168 cm above deck)
		return FVector(12610.0, 10540.0, 3481.0);

	case ETheWavesPerspective::Ship:
		// Fallback open upper waist deck spawn forward of main mast above berth
		return FTheWavesTsunamiMath::GodotMetersToUE(FVector(
			FTheWavesTsunamiMath::ShipCenterX,
			FTheWavesTsunamiMath::ShipFreeboard + 0.96,
			FTheWavesTsunamiMath::ShipCenterZ - 4.50));

	default:
		return FVector(185.0, -164.0, 3390.0);
	}
}

FRotator UTheWavesSimulationSubsystem::GetPerspectiveSpawnRotationUE(ETheWavesPerspective Perspective) const
{
	// In UE5, -Y is North/Ocean (Yaw = -90 deg), +X is East/Highway (Yaw = 0 deg)
	switch (Perspective)
	{
	case ETheWavesPerspective::Apartment:
		return FRotator(-6.0f, 150.0f, 0.0f); // Bed and window in view from the side of the room
	case ETheWavesPerspective::Rooftop:
		return FRotator(-3.0f, -100.0f, 0.0f); // Oblique view toward ocean & skyline gap
	case ETheWavesPerspective::Ship:
		return FRotator(-2.0f, -90.0f, 0.0f); // Looking forward toward river mouth & incoming crest
	default:
		return FRotator(-3.0f, -90.0f, 0.0f);
	}
}

void UTheWavesSimulationSubsystem::UpdateObserverState(const FVector& EyeWorldLocationUE)
{
	// Underwater submersion MUST ONLY activate on the exposed Rooftop when wave elevation
	// genuinely exceeds the observer's eye height. Never submerge inside the dry Apartment
	// or aboard the buoyant Tall Ship.
	if (ActivePerspective != ETheWavesPerspective::Rooftop || !TsunamiParams.bActive)
	{
		bRooftopObserverSubmerged = false;
		RooftopSubmersionDepthMeters = 0.0f;
		RooftopEmergeWetness = 0.0f;
		return;
	}

	const FVector2D EyeXZ = FTheWavesTsunamiMath::UEToGodotXZ(EyeWorldLocationUE);
	const double EyeY = FTheWavesTsunamiMath::UEToGodotY(EyeWorldLocationUE.Z);
	const FTheWavesWaveSample Sample = FTheWavesTsunamiMath::SampleOceanMeters(EyeXZ, SimTime, TsunamiParams);
	const bool bOverProtectedDeck =
		FMath::Abs(EyeXZ.X - FTheWavesTsunamiMath::RooftopSiteX) <= FTheWavesTsunamiMath::RooftopHalfSizeX
		&& FMath::Abs(EyeXZ.Y - FTheWavesTsunamiMath::RooftopSiteZ) <= FTheWavesTsunamiMath::RooftopHalfSizeZ;
	const double RenderedWaterHeight = bOverProtectedDeck
		? FMath::Min(Sample.ElevationMeters, FTheWavesTsunamiMath::RooftopDeckY + 0.04)
		: Sample.ElevationMeters;
	const double DepthAboveEye = RenderedWaterHeight - EyeY;

	RooftopSubmersionDepthMeters = static_cast<float>(FMath::Max(0.0, DepthAboveEye));
	const double SubFactor = FTheWavesTsunamiMath::SmoothStep(0.0, 0.45, DepthAboveEye);
	bRooftopObserverSubmerged = (DepthAboveEye > 0.02 && SubFactor > 0.05);

	const FVector2D Site(FTheWavesTsunamiMath::RooftopSiteX, FTheWavesTsunamiMath::RooftopSiteZ);
	const double SignedDist = FTheWavesTsunamiMath::SignedDistance(Site, SimTime, TsunamiParams);
	const double AtCrest = SimTime + SignedDist / FMath::Max(TsunamiParams.Speed, 0.01);
	const double SinceCrest = SimTime - AtCrest;
	const double Peak = FTheWavesTsunamiMath::SampleOceanMeters(Site, AtCrest, TsunamiParams).ElevationMeters;
	const double StoredWater = FTheWavesTsunamiMath::SmoothStep(
		FTheWavesTsunamiMath::RooftopDeckY - 0.23,
		FTheWavesTsunamiMath::RooftopDeckY + 1.0,
		Peak);
	const double Emerge = FTheWavesTsunamiMath::SmoothStep(-0.2, 2.5, SinceCrest)
		* (1.0 - FTheWavesTsunamiMath::SmoothStep(4.5, 22.0, SinceCrest))
		* (1.0 - SubFactor) * StoredWater;
	RooftopEmergeWetness = static_cast<float>(FMath::Clamp(Emerge, 0.0, 1.0));
}
