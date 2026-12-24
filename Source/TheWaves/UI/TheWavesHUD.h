#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "TheWavesHUD.generated.h"

/**
 * Minimal clean Canvas HUD displaying perspective, tsunami phase, wave elevation,
 * time-of-day, weather, scalability preset, smoothed FPS, and hotkey legend.
 * Toggleable at any time with H.
 */
UCLASS()
class THEWAVES_API ATheWavesHUD : public AHUD
{
	GENERATED_BODY()

public:
	ATheWavesHUD();

	virtual void DrawHUD() override;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "HUD")
	bool bHudVisible = true;

	UFUNCTION(BlueprintCallable, Category = "HUD")
	void ToggleHUDVisibility();

	UFUNCTION(BlueprintCallable, Category = "HUD")
	float GetSmoothedFps() const { return SmoothedFps; }

private:
	float SmoothedFps = 60.0f;
};
