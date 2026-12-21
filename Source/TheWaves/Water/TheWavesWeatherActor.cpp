#include "Water/TheWavesWeatherActor.h"

#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/VolumetricCloudComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/KismetMaterialLibrary.h"
#include "Materials/MaterialInterface.h"
#include "Materials/MaterialParameterCollection.h"
#include "Simulation/TheWavesSimulationSubsystem.h"

namespace
{
	FORCEINLINE float Smooth01(float Edge0, float Edge1, float X)
	{
		if (FMath::IsNearlyEqual(Edge0, Edge1))
		{
			return X < Edge0 ? 0.0f : 1.0f;
		}
		const float T = FMath::Clamp((X - Edge0) / (Edge1 - Edge0), 0.0f, 1.0f);
		return T * T * (3.0f - 2.0f * T);
	}

	FORCEINLINE float BellWindow(float X, float RiseStart, float RiseEnd, float FallStart, float FallEnd)
	{
		return Smooth01(RiseStart, RiseEnd, X) * (1.0f - Smooth01(FallStart, FallEnd, X));
	}
}

ATheWavesWeatherActor::ATheWavesWeatherActor()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.bStartWithTickEnabled = true;

	Root = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	RootComponent = Root;

	// Sun / Moon Directional Light (atmospheric coastal dusk by default)
	SunLight = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("SunLight"));
	SunLight->SetupAttachment(RootComponent);
	SunLight->SetMobility(EComponentMobility::Movable);
	SunLight->SetAtmosphereSunLight(true);
	SunLight->SetAtmosphereSunLightIndex(0);
	SunLight->SetIntensity(2.8f);
	SunLight->SetLightColor(FLinearColor(0.84f, 0.78f, 0.76f));
	SunLight->SetLightSourceAngle(8.0f);
	SunLight->SetCastShadows(true);
	SunLight->SetRelativeRotation(FRotator(-14.0f, -135.0f, 0.0f));

	// Physically based Sky Atmosphere
	SkyAtmosphere = CreateDefaultSubobject<USkyAtmosphereComponent>(TEXT("SkyAtmosphere"));
	SkyAtmosphere->SetupAttachment(RootComponent);
	SkyAtmosphere->SetMobility(EComponentMobility::Movable);

	// Real-time Volumetric Clouds
	VolumetricCloud = CreateDefaultSubobject<UVolumetricCloudComponent>(TEXT("VolumetricCloud"));
	VolumetricCloud->SetupAttachment(RootComponent);
	VolumetricCloud->SetMobility(EComponentMobility::Movable);
	VolumetricCloud->LayerBottomAltitude = 2.2f;
	VolumetricCloud->LayerHeight = 6.5f;
	VolumetricCloud->GroundAlbedo = FColor(56, 64, 76, 255);

	// Exponential Height Fog (coastal mist & storm haze — calibrated for clear skyline visibility)
	HeightFog = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("HeightFog"));
	HeightFog->SetupAttachment(RootComponent);
	HeightFog->SetMobility(EComponentMobility::Movable);
	HeightFog->SetFogDensity(0.0014f);
	HeightFog->SetFogHeightFalloff(0.18f);
	HeightFog->SetFogMaxOpacity(0.58f);
	HeightFog->SetFogInscatteringColor(FLinearColor(0.18f, 0.24f, 0.32f));
	HeightFog->SetStartDistance(2800.0f);
	HeightFog->SetVolumetricFog(true);

	// Real-time Sky Light for Lumen GI & generous cool ambient fill (never pitch-black shadows)
	SkyLight = CreateDefaultSubobject<USkyLightComponent>(TEXT("SkyLight"));
	SkyLight->SetupAttachment(RootComponent);
	SkyLight->SetMobility(EComponentMobility::Movable);
	SkyLight->bRealTimeCapture = true;
	SkyLight->SetIntensity(3.9f);
	SkyLight->SetLightColor(FLinearColor(0.58f, 0.68f, 0.82f));

	// Unbound PostProcess Volume (ACES Filmic + underwater Beer-Lambert blur/tint)
	PostProcess = CreateDefaultSubobject<UPostProcessComponent>(TEXT("PostProcess"));
	PostProcess->SetupAttachment(RootComponent);
	PostProcess->bUnbound = true;
	PostProcess->Priority = 10.0f;

	// Lightweight camera-following 3D rain curtain (hidden inside dry Apartment)
	RainCurtainMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("RainCurtainMesh"));
	RainCurtainMesh->SetupAttachment(RootComponent);
	RainCurtainMesh->SetMobility(EComponentMobility::Movable);
	RainCurtainMesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	RainCurtainMesh->SetCastShadow(false);
	RainCurtainMesh->bAffectDynamicIndirectLighting = false;
	RainCurtainMesh->bAffectDistanceFieldLighting = false;
	RainCurtainMesh->bReceivesDecals = false;
	RainCurtainMesh->SetRelativeScale3D(FVector(14.0f, 14.0f, 18.0f));
}

void ATheWavesWeatherActor::OnConstruction(const FTransform& Transform)
{
	Super::OnConstruction(Transform);
	EnsureAssetsLoaded();
	ForceUpdateWeather();
}

void ATheWavesWeatherActor::BeginPlay()
{
	Super::BeginPlay();
	EnsureAssetsLoaded();
	ForceUpdateWeather();
}

void ATheWavesWeatherActor::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	ForceUpdateWeather();
}

void ATheWavesWeatherActor::EnsureAssetsLoaded()
{
	if (!WaterMPC)
	{
		WaterMPC = LoadObject<UMaterialParameterCollection>(nullptr, TEXT("/Game/Water/MPC_TheWavesWater.MPC_TheWavesWater"));
	}
	if (!RainSheetMaterial)
	{
		RainSheetMaterial = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/VFX/M_TheWaves_RainSheet.M_TheWaves_RainSheet"));
	}
	if (RainCurtainMesh)
	{
		if (!RainCurtainMesh->GetStaticMesh())
		{
			if (UStaticMesh* CylMesh = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cylinder.Cylinder")))
			{
				RainCurtainMesh->SetStaticMesh(CylMesh);
			}
		}
		if (RainSheetMaterial)
		{
			RainCurtainMesh->SetMaterial(0, RainSheetMaterial);
		}
		RainCurtainMesh->SetCastShadow(false);
		RainCurtainMesh->bAffectDynamicIndirectLighting = false;
		RainCurtainMesh->bAffectDistanceFieldLighting = false;
		RainCurtainMesh->bReceivesDecals = false;
	}
}

void ATheWavesWeatherActor::ForceUpdateWeather()
{
	UWorld* World = GetWorld();
	if (!World)
	{
		return;
	}
	const UTheWavesSimulationSubsystem* Sim = World->GetSubsystem<UTheWavesSimulationSubsystem>();
	if (!Sim)
	{
		return;
	}

	UpdateLightingAndSky(Sim);
	UpdatePostProcess(Sim);
	UpdateRainCurtain(Sim);
}

void ATheWavesWeatherActor::UpdateLightingAndSky(const UTheWavesSimulationSubsystem* Sim)
{
	const float Hour = FMath::Fmod(Sim->TimeOfDayHours + 24.0f, 24.0f);

	// Smooth, continuous 24-hour time-of-day weights:
	//   Dawn:          5:30 -  7:30
	//   Day:           8:00 - 16:30
	//   Golden Sunset: 16:30 - 17:45
	//   Moody Dusk:    17:45 - 19:15 (default 18:00)
	//   Night:         19:30 -  5:00
	const float DawnWeight   = BellWindow(Hour, 5.0f, 6.2f, 7.2f, 8.3f);
	const float DayWeight    = BellWindow(Hour, 7.0f, 8.5f, 16.0f, 17.2f);
	const float SunsetWeight = BellWindow(Hour, 16.0f, 17.0f, 17.5f, 18.25f);
	const float DuskWeight   = BellWindow(Hour, 17.5f, 18.0f, 18.85f, 19.65f);
	const float NightWeight  = 1.0f - Smooth01(4.75f, 6.0f, Hour) * (1.0f - Smooth01(18.9f, 19.8f, Hour));

	const float SolarAngleRad = ((Hour - 6.0f) / 12.0f) * PI;
	const float SunSin = FMath::Sin(SolarAngleRad);
	const float Daylight = FMath::Clamp(DayWeight + DawnWeight * 0.55f + SunsetWeight * 0.65f + DuskWeight * 0.28f, 0.0f, 1.0f);

	const float Clarity = FMath::Clamp(Sim->SkyClarity, 0.0f, 1.0f);
	const float Flash = FMath::Clamp(Sim->LightningFlash, 0.0f, 1.0f);

	// 4 visibly distinct weather modes
	float WeatherSunDim = 1.0f;
	float WeatherSkyMult = 1.0f;
	float FogDensity = 0.0010f;
	float FogMaxOpacity = 0.58f;
	float SourceAngleDeg = 6.0f;
	float CloudDarkness = 0.5f;
	float EffectiveOvercast = 0.5f;

	switch (Sim->WeatherMode)
	{
	case ETheWavesWeatherMode::Clear:
		WeatherSunDim = FMath::Lerp(0.88f, 1.12f, Clarity);
		WeatherSkyMult = FMath::Lerp(0.95f, 1.10f, Clarity);
		FogDensity = FMath::Lerp(0.00068f, 0.00018f, Clarity);
		FogMaxOpacity = FMath::Lerp(0.45f, 0.22f, Clarity);
		SourceAngleDeg = FMath::Lerp(2.4f, 1.1f, Clarity);
		CloudDarkness = FMath::Lerp(0.28f, 0.05f, Clarity);
		EffectiveOvercast = FMath::Lerp(0.26f, 0.04f, Clarity);
		break;
	case ETheWavesWeatherMode::Windy:
		WeatherSunDim = 0.86f;
		WeatherSkyMult = 1.02f;
		FogDensity = 0.00088f;
		FogMaxOpacity = 0.50f;
		SourceAngleDeg = 4.8f;
		CloudDarkness = 0.45f;
		EffectiveOvercast = 0.42f;
		break;
	case ETheWavesWeatherMode::Rainy:
		WeatherSunDim = 0.66f;
		WeatherSkyMult = 0.98f;
		FogDensity = 0.00150f;
		FogMaxOpacity = 0.60f;
		SourceAngleDeg = 10.0f;
		CloudDarkness = 0.72f;
		EffectiveOvercast = 0.74f;
		break;
	case ETheWavesWeatherMode::Severe:
		WeatherSunDim = 0.46f;
		WeatherSkyMult = 0.88f;
		FogDensity = 0.00255f;
		FogMaxOpacity = 0.74f;
		SourceAngleDeg = 13.5f;
		CloudDarkness = 0.92f;
		EffectiveOvercast = 0.92f;
		break;
	}

	// Smoothly transition between sun arc (5:30..19:15) and moon arc (night)
	const bool bIsSunDominant = NightWeight < 0.72f;
	float ElevDeg = 32.0f;
	float AzimuthDeg = -135.0f;
	if (bIsSunDominant)
	{
		// Keep low dramatic angle at dawn/sunset/dusk (5-14 deg) and high crisp sun at midday (up to 64 deg)
		const float RawElev = FMath::RadiansToDegrees(FMath::Asin(FMath::Clamp(SunSin, 0.0f, 0.90f)));
		ElevDeg = FMath::Clamp(FMath::Max(RawElev, 5.5f), 5.5f, 64.0f);
		AzimuthDeg = FMath::Lerp(-60.0f, -162.0f, FMath::Clamp((Hour - 5.5f) / 13.5f, 0.0f, 1.0f));
	}
	else
	{
		// Moonlit night arc high enough to cast crisp moonlit highlights across the ocean & skyline
		const float NightHours = (Hour >= 19.0f) ? (Hour - 19.0f) : (Hour + 5.0f); // 0..10h
		const float NightFrac = FMath::Clamp(NightHours / 10.0f, 0.0f, 1.0f);
		ElevDeg = FMath::Lerp(24.0f, 40.0f, FMath::Sin(NightFrac * PI));
		AzimuthDeg = FMath::Lerp(-85.0f, -150.0f, NightFrac);
	}
	const FRotator LightRot(-ElevDeg, AzimuthDeg, 0.0f);

	if (SunLight)
	{
		SunLight->SetRelativeRotation(LightRot);
		SunLight->SetLightSourceAngle(SourceAngleDeg);

		// Continuous 24-hour key light colors
		const FLinearColor NightCol(0.50f, 0.66f, 0.96f);     // Cool silver-blue moonlight
		const FLinearColor DawnCol(1.00f, 0.72f, 0.46f);      // Warm amber sunrise
		const FLinearColor DayCol(1.00f, 0.98f, 0.94f);       // Crisp coastal daylight
		const FLinearColor SunsetCol(1.00f, 0.60f, 0.28f);    // Dramatic golden-orange sunset
		const FLinearColor DuskCol(0.84f, 0.78f, 0.86f);      // Atmospheric slate-violet dusk
		const FLinearColor OvercastTint(0.78f, 0.85f, 0.94f); // Cool storm-filtered daylight
		const FLinearColor LightningCol(0.78f, 0.90f, 1.00f);

		FLinearColor BaseCol = NightCol;
		BaseCol = FMath::Lerp(BaseCol, DawnCol, DawnWeight);
		BaseCol = FMath::Lerp(BaseCol, DayCol, DayWeight);
		BaseCol = FMath::Lerp(BaseCol, SunsetCol, SunsetWeight);
		BaseCol = FMath::Lerp(BaseCol, DuskCol, DuskWeight);

		// Blend softly toward cool overcast slate in Rainy/Severe, preserving golden sunset/dawn character in Clear/Windy
		BaseCol = FMath::Lerp(BaseCol, OvercastTint, EffectiveOvercast * 0.58f);
		BaseCol = FMath::Lerp(BaseCol, LightningCol, Flash * 0.88f);
		SunLight->SetLightColor(BaseCol);

		// Continuous 24-hour key light intensity (generous & legible across all 24h)
		// Night: ~1.5 | Dusk: ~2.8 | Dawn: ~5.2 | Sunset: ~6.8 | Day: ~9.8
		float BaseIntensity = 1.55f;
		BaseIntensity = FMath::Lerp(BaseIntensity, 5.20f, DawnWeight);
		BaseIntensity = FMath::Lerp(BaseIntensity, 9.80f, DayWeight);
		BaseIntensity = FMath::Lerp(BaseIntensity, 6.80f, SunsetWeight);
		BaseIntensity = FMath::Lerp(BaseIntensity, 2.85f, DuskWeight);

		// Keep night/dusk key light usable even in Severe storm
		const float MinWeatherFloor = FMath::Lerp(0.75f, 0.46f, DayWeight);
		const float AppliedWeatherDim = FMath::Max(WeatherSunDim, MinWeatherFloor);
		SunLight->SetIntensity(BaseIntensity * AppliedWeatherDim + Flash * 18.0f);
	}

	if (SkyLight)
	{
		// Strong, well-calibrated SkyLight fill so buildings, rooftop, and ship are NEVER pitch black!
		// Night: ~2.6 | Dusk (18:00): ~4.0 | Dawn/Sunset: ~3.8 | Day: ~4.2
		float SkyBase = 2.65f;
		SkyBase = FMath::Lerp(SkyBase, 3.75f, DawnWeight);
		SkyBase = FMath::Lerp(SkyBase, 4.25f, DayWeight);
		SkyBase = FMath::Lerp(SkyBase, 3.85f, SunsetWeight);
		SkyBase = FMath::Lerp(SkyBase, 4.05f, DuskWeight);

		SkyLight->SetIntensity(SkyBase * WeatherSkyMult + Flash * 5.8f);

		const FLinearColor NightAmb(0.36f, 0.48f, 0.74f);
		const FLinearColor DawnAmb(0.68f, 0.66f, 0.78f);
		const FLinearColor DayAmb(0.76f, 0.86f, 0.98f);
		const FLinearColor SunsetAmb(0.78f, 0.64f, 0.66f);
		const FLinearColor DuskAmb(0.56f, 0.66f, 0.82f);
		const FLinearColor StormAmb(0.50f, 0.60f, 0.74f);

		FLinearColor AmbCol = NightAmb;
		AmbCol = FMath::Lerp(AmbCol, DawnAmb, DawnWeight);
		AmbCol = FMath::Lerp(AmbCol, DayAmb, DayWeight);
		AmbCol = FMath::Lerp(AmbCol, SunsetAmb, SunsetWeight);
		AmbCol = FMath::Lerp(AmbCol, DuskAmb, DuskWeight);
		AmbCol = FMath::Lerp(AmbCol, StormAmb, EffectiveOvercast * 0.50f);
		AmbCol = FMath::Lerp(AmbCol, FLinearColor(0.74f, 0.86f, 1.0f), Flash * 0.75f);
		SkyLight->SetLightColor(AmbCol);
	}

	if (VolumetricCloud)
	{
		// Hide thick cloud deck when Clear + very high SkyClarity so blue sky shines brightly
		const bool bShowClouds = !(Sim->WeatherMode == ETheWavesWeatherMode::Clear && Clarity > 0.92f);
		VolumetricCloud->SetVisibility(bShowClouds);

		// Cloud albedo adapts smoothly to both weather mode and daylight
		const float Bright = FMath::Lerp(0.35f, 1.0f, Daylight) * (1.0f - CloudDarkness * 0.58f);
		const uint8 R = static_cast<uint8>(FMath::Clamp(FMath::Lerp(48.0f, 185.0f, Bright), 36.0f, 220.0f));
		const uint8 G = static_cast<uint8>(FMath::Clamp(FMath::Lerp(54.0f, 192.0f, Bright), 42.0f, 226.0f));
		const uint8 B = static_cast<uint8>(FMath::Clamp(FMath::Lerp(66.0f, 204.0f, Bright), 52.0f, 236.0f));
		VolumetricCloud->GroundAlbedo = FColor(R, G, B, 255);
	}

	if (HeightFog)
	{
		const float EventFogBoost = Sim->bEventTriggered ? 1.14f : 1.0f;
		HeightFog->SetFogDensity(FogDensity * EventFogBoost);
		HeightFog->SetFogMaxOpacity(FogMaxOpacity);

		const FLinearColor NightFog(0.055f, 0.082f, 0.135f);  // Moonlit slate-blue night haze (legible!)
		const FLinearColor DawnFog(0.42f, 0.34f, 0.36f);      // Warm misty sunrise horizon
		const FLinearColor DayFog(0.46f, 0.58f, 0.70f);       // Bright crisp coastal sky haze
		const FLinearColor SunsetFog(0.52f, 0.34f, 0.26f);    // Golden-orange sunset glow
		const FLinearColor DuskFog(0.18f, 0.24f, 0.33f);      // Atmospheric stormy slate dusk

		FLinearColor FogCol = NightFog;
		FogCol = FMath::Lerp(FogCol, DawnFog, DawnWeight);
		FogCol = FMath::Lerp(FogCol, DayFog, DayWeight);
		FogCol = FMath::Lerp(FogCol, SunsetFog, SunsetWeight);
		FogCol = FMath::Lerp(FogCol, DuskFog, DuskWeight);

		// Slightly desaturate/cool fog in Rainy/Severe
		const FLinearColor StormMist(0.20f, 0.26f, 0.34f);
		FogCol = FMath::Lerp(FogCol, StormMist * FMath::Lerp(0.55f, 1.35f, Daylight), EffectiveOvercast * 0.45f);
		FogCol += FLinearColor(0.32f, 0.44f, 0.58f) * Flash;
		HeightFog->SetFogInscatteringColor(FogCol);
	}

	if (WaterMPC && GetWorld())
	{
		const FVector SunDir = -LightRot.Vector(); // Direction toward sun/moon
		UKismetMaterialLibrary::SetVectorParameterValue(
			GetWorld(),
			WaterMPC,
			TEXT("SunDirection"),
			FLinearColor(SunDir.X, SunDir.Y, SunDir.Z, 1.0f));
	}
}

void ATheWavesWeatherActor::UpdatePostProcess(const UTheWavesSimulationSubsystem* Sim)
{
	if (!PostProcess)
	{
		return;
	}

	const float Hour = FMath::Fmod(Sim->TimeOfDayHours + 24.0f, 24.0f);
	const float SunSin = FMath::Sin(((Hour - 6.0f) / 12.0f) * PI);
	const float Daylight = FMath::Clamp((SunSin + 0.18f) / 0.85f, 0.0f, 1.0f);

	FPostProcessSettings& PP = PostProcess->Settings;

	// Balanced ACES Filmic exposure that keeps Dawn, Day, Sunset, Dusk, and Moonlit Night clearly readable
	PP.bOverride_AutoExposureMethod = true;
	PP.AutoExposureMethod = EAutoExposureMethod::AEM_Histogram;
	PP.bOverride_AutoExposureMinBrightness = true;
	PP.AutoExposureMinBrightness = FMath::Lerp(0.14f, 0.45f, Daylight);
	PP.bOverride_AutoExposureMaxBrightness = true;
	PP.AutoExposureMaxBrightness = FMath::Lerp(1.60f, 2.40f, Daylight);
	PP.bOverride_AutoExposureBias = true;
	PP.AutoExposureBias = FMath::Lerp(0.18f, 0.0f, Daylight);

	PP.bOverride_FilmSlope = true;
	PP.FilmSlope = 0.88f;
	PP.bOverride_FilmToe = true;
	PP.FilmToe = 0.52f;
	PP.bOverride_BloomIntensity = true;
	PP.BloomIntensity = 0.42f + Sim->LightningFlash * 0.55f;
	PP.bOverride_VignetteIntensity = true;

	const float SubDepthM = FMath::Max(Sim->RooftopSubmersionDepthMeters, 0.0f);
	const float SubAlpha = Sim->bRooftopObserverSubmerged
		? FMath::Clamp(SubDepthM / 1.4f, 0.25f, 1.0f)
		: FMath::Clamp(Sim->RooftopEmergeWetness * 0.35f, 0.0f, 0.35f);

	// Underwater Beer-Lambert emerald-teal absorption tint & blur when Rooftop observer is submerged
	PP.bOverride_SceneColorTint = true;
	const FLinearColor DryTint(1.0f, 1.0f, 1.0f, 1.0f);
	const FLinearColor UnderwaterTint(0.26f, 0.64f, 0.60f, 1.0f);
	PP.SceneColorTint = FMath::Lerp(DryTint, UnderwaterTint, SubAlpha);

	PP.VignetteIntensity = FMath::Lerp(0.26f, 0.78f, SubAlpha);

	PP.bOverride_SceneFringeIntensity = true;
	PP.SceneFringeIntensity = FMath::Lerp(0.12f, 2.2f, SubAlpha);

	PP.bOverride_DepthOfFieldFocalDistance = true;
	PP.bOverride_DepthOfFieldFstop = true;
	PP.DepthOfFieldFocalDistance = FMath::Lerp(10000.0f, 180.0f, SubAlpha);
	PP.DepthOfFieldFstop = FMath::Lerp(11.0f, 1.6f, SubAlpha);
}

void ATheWavesWeatherActor::UpdateRainCurtain(const UTheWavesSimulationSubsystem* Sim)
{
	if (!RainCurtainMesh)
	{
		return;
	}

	const bool bShowRain = (Sim->RainIntensity > 0.04f)
		&& (Sim->ActivePerspective != ETheWavesPerspective::Apartment)
		&& !Sim->bRooftopObserverSubmerged;

	RainCurtainMesh->SetVisibility(bShowRain);
	if (!bShowRain)
	{
		return;
	}

	if (UWorld* World = GetWorld())
	{
		if (APlayerController* PC = World->GetFirstPlayerController())
		{
			FVector CamLoc;
			FRotator CamRot;
			PC->GetPlayerViewPoint(CamLoc, CamRot);
			RainCurtainMesh->SetWorldLocation(CamLoc);
		}
	}
}
