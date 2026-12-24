#pragma once

#include "CoreMinimal.h"
#include "Widgets/SCompoundWidget.h"
#include "Engine/Texture2D.h"
#include "UObject/StrongObjectPtr.h"
#include "Simulation/TheWavesSimulationSubsystem.h"

class ATheWavesHUD;
struct FSlateBrush;

/**
 * Interactive dark-glass Slate menu & settings panel (Godot-style) toggled with Tab / Esc.
 * Controls Perspectives, 24h Time-of-Day slider, Weather modes + Clarity/Rain/Wind sliders,
 * Tsunami playback (Trigger, Pause/Resume, Reset, 1x/2x/4x/8x, Siren toggle), and Graphics Quality + FPS.
 */
class THEWAVES_API STheWavesMenuWidget : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(STheWavesMenuWidget) : _Startup(false) {}
		SLATE_ARGUMENT(bool, Startup)
		SLATE_ARGUMENT(UTheWavesSimulationSubsystem*, SimSubsystem)
		SLATE_ARGUMENT(ATheWavesHUD*, HudActor)
		SLATE_EVENT(FSimpleDelegate, OnRequestClose)
        SLATE_EVENT(FSimpleDelegate, ReturnToTitle)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);

	#if !UE_BUILD_SHIPPING
    bool ReviewClick(const FString& Text);
    mutable TMap<FString,TWeakPtr<class SButton>> ReviewButtons;
#endif
    virtual bool SupportsKeyboardFocus() const override { return true; }
	virtual FReply OnPreviewKeyDown(const FGeometry& MyGeometry, const FKeyEvent& InKeyEvent) override;

private:
	enum class EPage { Home, Controls, Scenario, Settings };
	EPage Page = EPage::Home;
	bool bStartup = false;
	TStrongObjectPtr<UTexture2D> BreakerTexture;
	TSharedPtr<FSlateBrush> Breaker;
	TSharedRef<SWidget> MakeWaveSlider(int32 Index);
	TWeakObjectPtr<UTheWavesSimulationSubsystem> SimSubsystem;
	TWeakObjectPtr<ATheWavesHUD> HudActor;
	FSimpleDelegate OnRequestClose,ReturnToTitle;
    int32 Tab=0;
    TSharedRef<SWidget> TextChoice(TAttribute<FText>,TFunction<bool()>,TFunction<void()>,bool) const;

	TSharedRef<SWidget> MakeSectionHeader(const FString& Title) const;
	TSharedRef<SWidget> MakeToggleButton(
		const FString& Label,
		TFunction<bool()> IsActiveFn,
		TFunction<void()> OnClickedFn) const;
	TSharedRef<SWidget> MakeActionButton(
		TAttribute<FText> LabelAttr,
		TFunction<void()> OnClickedFn,
		const FLinearColor& AccentBg) const;
	TSharedRef<SWidget> MakeSliderRow(
		const FString& Label,
		TAttribute<FText> ValueTextAttr,
		TAttribute<float> ValueAttr,
		TFunction<void(float)> OnChangedFn,
		TAttribute<bool> IsEnabledAttr = true) const;

	FText GetTimeOfDayText() const;
	FText GetFpsText() const;
	FText GetPhaseStatusText() const;
	FText GetPauseButtonText() const;
	FText GetPercentText(float Value) const;
};
