#pragma once

#include "CoreMinimal.h"
#include "GameFramework/PlayerController.h"
#include "TheWavesPlayerController.generated.h"

class STheWavesMenuWidget;
class SWidget;

/**
 * Handles all The Waves hotkeys and the interactive Slate menu (Tab / Esc):
 *   Tab/Esc : Toggle interactive dark-glass Settings & Simulation Menu
 *   1/2/3   : Switch Apartment / Rooftop / Tall Ship WITHOUT resetting SimTime
 *   T       : Trigger Tsunami
 *   P       : Pause / Resume
 *   R       : Reset Simulation
 *   [ / ]   : Decrease / Increase TimeScale (1x / 2x / 4x / 8x)
 *   F1      : Cycle Weather Mode (Clear / Rainy / Windy / Severe)
 *   F2      : Cycle Time of Day
 *   M       : Toggle Siren
 *   G       : Cycle Graphics Scalability (Low / High / Ultra)
 *   H       : Toggle HUD
 */
UCLASS()
class THEWAVES_API ATheWavesPlayerController : public APlayerController
{
	GENERATED_BODY()

public:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;
	virtual void SetupInputComponent() override;
	virtual void PlayerTick(float DeltaTime) override;

	UFUNCTION(BlueprintCallable, Category = "UI")
	bool IsMenuOpen() const { return bMenuOpen; }

	UFUNCTION(BlueprintCallable, Category = "UI")
	void SetMenuOpen(bool bOpen);

	UFUNCTION(BlueprintCallable, Category = "UI")
	void ToggleMenu();

private:
#if !UE_BUILD_SHIPPING
	bool bVesselReview = false;
	void TickVesselReview();
	void TickPlayabilityReview(float DeltaTime);
	bool bPlayabilityReview = false;
	bool bReviewHeading = false;
	bool bReviewFailed = false;
	int32 ReviewCase = 0;
	float ReviewSeconds = 0.0f;
	int32 MouseCheck = 0;
	FRotator MouseStart = FRotator::ZeroRotator;
	FVector ReviewStart = FVector::ZeroVector;
#endif
	void OnSelectApartment();
	void OnSelectRooftop();
	void OnSelectShip();
	void ToggleVesselCamera();
	void OnTriggerTsunami();
	void OnTogglePause();
	void OnResetSimulation();
	void OnSlowDownTime();
	void OnSpeedUpTime();
	void OnCycleWeather();
	void OnCycleTimeOfDay();
	void OnToggleSiren();
	void OnCycleScalability();
	void OnToggleHUD();
	void OnToggleMenu();

	bool bMenuOpen = false;
	bool bStartScreen = false;
	bool bRestoreCapture = false;
	bool bHadFocus = false;
	void CaptureLook();
	TSharedPtr<STheWavesMenuWidget> MenuWidget;
	TSharedPtr<SWidget> MenuViewportContainer;
};
