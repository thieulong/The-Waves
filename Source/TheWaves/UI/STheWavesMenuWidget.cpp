#include "UI/STheWavesMenuWidget.h"

#include "Styling/CoreStyle.h"
#include "Brushes/SlateImageBrush.h"
#include "ImageUtils.h"
#include "Engine/Texture2D.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SScaleBox.h"
#include "UI/TheWavesHUD.h"
#include "Widgets/Input/SButton.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/Input/SCheckBox.h"
#include "Widgets/Input/SSlider.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SSpacer.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace TheWavesMenuStyle
{
	static const FLinearColor BackdropScrim(0.01f, 0.02f, 0.03f, 0.36f);
	static const FLinearColor PanelBorder(0.83f, 0.59f, 0.32f, 0.23f);
	static const FLinearColor PanelBg(0.024f, 0.032f, 0.049f, 0.94f);
	static const FLinearColor CardBg(0.06f, 0.09f, 0.13f, 0.85f);
	static const FLinearColor ActiveBtn(0.44f, 0.17f, 0.09f, 1.0f);
	static const FLinearColor InactiveBtn(0.022f, 0.060f, 0.090f, 0.93f);
	static const FLinearColor TriggerBtn(0.68f, 0.22f, 0.18f, 0.95f);
	static const FLinearColor AccentText(1.f, 0.77f, 0.48f, 1.0f);
	static const FLinearColor PrimaryText(0.93f, 0.96f, 0.98f, 1.0f);
	static const FLinearColor MutedText(0.68f, 0.76f, 0.82f, 0.95f);
}

static FSlateFontInfo TideFont(float Size,bool Brush=false)
{
    static auto Ink=MakeShared<FCompositeFont>(FName("Regular"),FPaths::ProjectContentDir()/TEXT("Slate/CaveatBrush-Regular.ttf"),EFontHinting::Default,EFontLoadingPolicy::LazyLoad);
    static auto Body=MakeShared<FCompositeFont>(FName("Regular"),FPaths::ProjectContentDir()/TEXT("Slate/AlegreyaSans-Medium.ttf"),EFontHinting::Default,EFontLoadingPolicy::LazyLoad);
    return FSlateFontInfo(Brush?Ink:Body,Size);
}

void STheWavesMenuWidget::Construct(const FArguments& InArgs)
{
	SimSubsystem = InArgs._SimSubsystem;
	HudActor = InArgs._HudActor;
	ReturnToTitle=InArgs._ReturnToTitle;
    OnRequestClose = InArgs._OnRequestClose;

	bStartup = InArgs._Startup;
	Page = bStartup ? EPage::Home : EPage::Settings;
	using namespace TheWavesMenuStyle;
	const FSlateBrush* WhiteBrush = FCoreStyle::Get().GetBrush("WhiteBrush");
	if (bStartup)
	{
		if (auto* Texture = FImageUtils::ImportFileAsTexture2D(FPaths::ProjectContentDir()/TEXT("Slate/Breaker.png")))
		{
			BreakerTexture.Reset(Texture);
			Breaker = MakeShared<FSlateImageBrush>(Texture,FVector2D(1672,941));
		}
	}
	auto Front = SNew(SVerticalBox);

    Front->AddSlot().AutoHeight().HAlign(HAlign_Center).Padding(0,0,0,16)
    [SNew(STextBlock).Text(FText::FromString(TEXT(" The Waves ")))
        .Justification(ETextJustify::Center).ShadowOffset(FVector2D(1,3))
        .ShadowColorAndOpacity(FLinearColor(0,0,.02,.64))
        .Font_Lambda([this]{return TideFont(Page==EPage::Home?99:64,true);})
        .ColorAndOpacity(FLinearColor(1,.93,.79))];
	auto Show = [this](EPage P){ return Page == P ? EVisibility::Visible : EVisibility::Collapsed; };
	auto Button = [&](EPage P, const TCHAR* Title, TFunction<void()> Action, FLinearColor Colour)
	{
		Front->AddSlot().AutoHeight()
		[
			SNew(SBox).Visibility_Lambda([Show,P]{return Show(P);}).Padding(FMargin(0,4)).HeightOverride(62)
			[ MakeActionButton(FText::FromString(Title), Action, Colour) ]
		];
	};
	Button(EPage::Home,TEXT("Start"),[this]{Page=EPage::Scenario;},ActiveBtn);
	Button(EPage::Home,TEXT("Controls"),[this]{Page=EPage::Controls;},InactiveBtn);
	Button(EPage::Home,TEXT("Quit"),[]{FPlatformMisc::RequestExit(false);},InactiveBtn);
	auto Guide=SNew(SHorizontalBox).Visibility_Lambda([Show]{return Show(EPage::Controls);});
    Front->AddSlot().AutoHeight().Padding(0,0,0,16)[Guide];
    auto Column=[&](const TCHAR* Title, std::initializer_list<TPair<const TCHAR*,const TCHAR*>> Items)
    {
        auto List=SNew(SVerticalBox);
        Guide->AddSlot().Padding(14,0)[List];
        List->AddSlot().AutoHeight().Padding(0,0,0,10)
        [SNew(STextBlock).Text(FText::FromString(Title)).Font(TideFont(29,true)).ColorAndOpacity(AccentText)];
        for(const auto& Item:Items)
        {
            List->AddSlot().AutoHeight().Padding(0,4)
            [SNew(SHorizontalBox)
              +SHorizontalBox::Slot()[SNew(STextBlock).Text(FText::FromString(Item.Key)).Font(TideFont(17)).ColorAndOpacity(PrimaryText)]
              +SHorizontalBox::Slot().AutoWidth()[SNew(STextBlock).Text(FText::FromString(Item.Value)).Font(TideFont(17)).ColorAndOpacity(FLinearColor(.44,1.,.89))]];
        }
    };
    Column(TEXT("Explore"),{
        {TEXT("Walk"),TEXT("WASD or arrows")},{TEXT("Look"),TEXT("Mouse or IJKL")},
        {TEXT("Recapture mouse"),TEXT("F")},{TEXT("Change view"),TEXT("1   2   3")},
        {TEXT("Ship camera"),TEXT("V")},{TEXT("Statistics"),TEXT("H")},
        {TEXT("Settings"),TEXT("Esc or Tab")}});
    Column(TEXT("The tide"),{
        {TEXT("Trigger wave"),TEXT("T")},{TEXT("Reset"),TEXT("R")},
        {TEXT("Pause or resume"),TEXT("P")},{TEXT("Time scale"),TEXT("[   ]")},
        {TEXT("Warning siren"),TEXT("M")},{TEXT("Weather / time"),TEXT("F1   F2")},
        {TEXT("Graphics"),TEXT("G")}});
    Front->AddSlot().AutoHeight().Padding(0,8,0,10)
    [SNew(STextBlock).Visibility_Lambda([Show]{return Show(EPage::Controls);}).Justification(ETextJustify::Center)
        .Text(FText::FromString(TEXT("Setup     Height  Z X      Speed  A S      Delay  D      Opacity  V B")))
        .Font(TideFont(14)).ColorAndOpacity(AccentText)];
    Front->AddSlot().AutoHeight()[SNew(STextBlock).Visibility_Lambda([Show]{return Show(EPage::Scenario);})
		.Font(TideFont(29)).Justification(ETextJustify::Center).Margin(FMargin(0,0,0,14)).Text(FText::FromString(TEXT("Choose your viewpoint"))).ColorAndOpacity(AccentText)];
	auto Scenario = [&](const TCHAR* Name, ETheWavesPerspective Place)
	{
		Button(EPage::Scenario,Name,[this,Place]{
			if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(Place);
			Page=EPage::Settings;
		},ActiveBtn);
	};
	Scenario(TEXT("Apartment"),ETheWavesPerspective::Apartment);
	Scenario(TEXT("Rooftop"),ETheWavesPerspective::Rooftop);
	Scenario(TEXT("Ship"),ETheWavesPerspective::Ship);
	for (auto P : {EPage::Controls,EPage::Scenario})
		Button(P,TEXT("Back"),[this]{Page=EPage::Home;},InactiveBtn);


    auto Tabs=SNew(SHorizontalBox);
    int32 Index=0;
    for(const TCHAR* Name:{TEXT("Wave"),TEXT("Weather"),TEXT("Playback & graphics")})
    {
        Tabs->AddSlot()[MakeToggleButton(Name,[this,Index]{return Tab==Index;},[this,Index]{Tab=Index;})];
        ++Index;
    }
    ChildSlot
    [
        SNew(SOverlay)
        +SOverlay::Slot()
        [SNew(SScaleBox).Stretch(EStretch::ScaleToFill).Clipping(EWidgetClipping::ClipToBounds)
            .Visibility_Lambda([this]{return Breaker.IsValid() && (bStartup || Page!=EPage::Settings) ? EVisibility::HitTestInvisible:EVisibility::Collapsed;})
            [SNew(SImage).Image(Breaker.Get())]]
        +SOverlay::Slot()
        [SNew(SBorder).BorderImage(WhiteBrush).Visibility(EVisibility::HitTestInvisible)
            .BorderBackgroundColor_Lambda([this]{return FLinearColor(.003,.012,.023,Page==EPage::Settings?.82:Page==EPage::Controls?.83:.48);})]
        +SOverlay::Slot().Padding(18,8).HAlign(HAlign_Center).VAlign(VAlign_Center)
        [SNew(SBox).WidthOverride(660)
          [SNew(SScrollBox)
            +SScrollBox::Slot()[SNew(SBox).Visibility_Lambda([this]{return Page==EPage::Settings?EVisibility::Collapsed:EVisibility::Visible;})[Front]]
            +SScrollBox::Slot()
            [SNew(SVerticalBox).Visibility_Lambda([Show]{return Show(EPage::Settings);})
              +SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Center)
              [SNew(STextBlock).Text(FText::FromString(bStartup?TEXT(" Set the scene "):TEXT(" The Waves "))).Font(TideFont(40,true)).ColorAndOpacity(PrimaryText)]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 4.0f, 0.0f, 12.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(0.0f, 0.0f, 4.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Apartment"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ActivePerspective == ETheWavesPerspective::Apartment; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(ETheWavesPerspective::Apartment); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Rooftop"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ActivePerspective == ETheWavesPerspective::Rooftop; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(ETheWavesPerspective::Rooftop); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(4.0f, 0.0f, 0.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Ship"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ActivePerspective == ETheWavesPerspective::Ship; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(ETheWavesPerspective::Ship); })
							]
						]

              +SVerticalBox::Slot().AutoHeight().Padding(0,2,0,12)[Tabs]
              +SVerticalBox::Slot().AutoHeight()
              [SNew(SVerticalBox).Visibility_Lambda([this]{return Tab==0?EVisibility::Visible:EVisibility::Collapsed;})
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(0)]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(1)]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(2)]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(3)]
                        + SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(4)]

              ]
              +SVerticalBox::Slot().AutoHeight()
              [SNew(SVerticalBox).Visibility_Lambda([this]{return Tab==1?EVisibility::Visible:EVisibility::Collapsed;})
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 4.0f, 0.0f, 12.0f)
						[
							MakeSliderRow(
								TEXT("Clock"),
								TAttribute<FText>::CreateSP(this, &STheWavesMenuWidget::GetTimeOfDayText),
								TAttribute<float>::CreateLambda([this]() -> float
								{
									return SimSubsystem.IsValid() ? FMath::Clamp(SimSubsystem->TimeOfDayHours / 24.0f, 0.0f, 1.0f) : 0.75f;
								}),
								[this](float NormVal)
								{
									if (SimSubsystem.IsValid())
									{
										SimSubsystem->SetTimeOfDayHours(NormVal * 24.0f);
									}
								})
						]

						// --- Weather Modes & Live Sliders ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						[
							MakeSectionHeader(TEXT("Weather"))
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 4.0f, 0.0f, 6.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(0.0f, 0.0f, 3.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Clear"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->WeatherMode == ETheWavesWeatherMode::Clear; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetWeatherMode(ETheWavesWeatherMode::Clear); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(3.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Rainy"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->WeatherMode == ETheWavesWeatherMode::Rainy; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetWeatherMode(ETheWavesWeatherMode::Rainy); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(3.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Windy"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->WeatherMode == ETheWavesWeatherMode::Windy; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetWeatherMode(ETheWavesWeatherMode::Windy); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(3.0f, 0.0f, 0.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Severe"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->WeatherMode == ETheWavesWeatherMode::Severe; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetWeatherMode(ETheWavesWeatherMode::Severe); })
							]
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 2.0f)
						[
							MakeSliderRow(
								TEXT("Sky Clarity"),
								TAttribute<FText>::CreateLambda([this]() -> FText
								{
									return GetPercentText(SimSubsystem.IsValid() ? SimSubsystem->SkyClarity : 0.65f);
								}),
								TAttribute<float>::CreateLambda([this]() -> float
								{
									return SimSubsystem.IsValid() ? SimSubsystem->SkyClarity : 0.65f;
								}),
								[this](float Val)
								{
									if (SimSubsystem.IsValid()) SimSubsystem->SetSkyClarity(Val);
								},
								TAttribute<bool>::CreateLambda([this]() -> bool
								{
									return !SimSubsystem.IsValid() || SimSubsystem->WeatherMode == ETheWavesWeatherMode::Clear;
								}))
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 2.0f)
						[
							MakeSliderRow(
								TEXT("Rain Intensity"),
								TAttribute<FText>::CreateLambda([this]() -> FText
								{
									return GetPercentText(SimSubsystem.IsValid() ? SimSubsystem->RainIntensity : 0.38f);
								}),
								TAttribute<float>::CreateLambda([this]() -> float
								{
									return SimSubsystem.IsValid() ? SimSubsystem->RainIntensity : 0.38f;
								}),
								[this](float Val)
								{
									if (SimSubsystem.IsValid()) SimSubsystem->SetRainIntensity(Val);
								})
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 2.0f, 0.0f, 12.0f)
						[
							MakeSliderRow(
								TEXT("Wind Strength"),
								TAttribute<FText>::CreateLambda([this]() -> FText
								{
									return GetPercentText(SimSubsystem.IsValid() ? SimSubsystem->WindStrength : 0.68f);
								}),
								TAttribute<float>::CreateLambda([this]() -> float
								{
									return SimSubsystem.IsValid() ? SimSubsystem->WindStrength : 0.68f;
								}),
								[this](float Val)
								{
									if (SimSubsystem.IsValid()) SimSubsystem->SetWindStrength(Val);
								})
						]

              ]
              +SVerticalBox::Slot().AutoHeight()
              [SNew(SVerticalBox).Visibility_Lambda([this]{return Tab==2?EVisibility::Visible:EVisibility::Collapsed;})
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 4.0f, 0.0f, 6.0f)
						[
							SNew(SHorizontalBox).Visibility(bStartup ? EVisibility::Collapsed : EVisibility::Visible)
							+ SHorizontalBox::Slot()
							.FillWidth(1.2f)
							.Padding(0.0f, 0.0f, 4.0f, 0.0f)
							[
								MakeActionButton(
									FText::FromString(TEXT("Trigger wave")),
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->TriggerTsunami(); },
									TheWavesMenuStyle::TriggerBtn)
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(2.0f, 0.0f)
							[
								MakeActionButton(
									TAttribute<FText>::CreateSP(this, &STheWavesMenuWidget::GetPauseButtonText),
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->TogglePause(); },
									TheWavesMenuStyle::InactiveBtn)
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(4.0f, 0.0f, 0.0f, 0.0f)
							[
								MakeActionButton(
									FText::FromString(TEXT("Reset")),
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->ResetSimulation(); },
									TheWavesMenuStyle::InactiveBtn)
							]
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 2.0f, 0.0f, 6.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot()
							.AutoWidth()
							.VAlign(VAlign_Center)
							.Padding(0.0f, 0.0f, 10.0f, 0.0f)
							[
								SNew(STextBlock)
								.Text(FText::FromString(TEXT("Time scale")))
								.Font(TideFont(16))
								.ColorAndOpacity(TheWavesMenuStyle::MutedText)
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("1x"),
									[this]() { return SimSubsystem.IsValid() && FMath::IsNearlyEqual(SimSubsystem->TimeScale, 1.0f, 0.1f); },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetTimeScale(1.0f); })
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("2x"),
									[this]() { return SimSubsystem.IsValid() && FMath::IsNearlyEqual(SimSubsystem->TimeScale, 2.0f, 0.1f); },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetTimeScale(2.0f); })
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("4x"),
									[this]() { return SimSubsystem.IsValid() && FMath::IsNearlyEqual(SimSubsystem->TimeScale, 4.0f, 0.1f); },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetTimeScale(4.0f); })
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("8x"),
									[this]() { return SimSubsystem.IsValid() && FMath::IsNearlyEqual(SimSubsystem->TimeScale, 8.0f, 0.1f); },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetTimeScale(8.0f); })
							]
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 2.0f, 0.0f, 12.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot()
							.AutoWidth()
							.VAlign(VAlign_Center)
							[
								SNew(SCheckBox)
								.IsChecked_Lambda([this]() -> ECheckBoxState
								{
									return (SimSubsystem.IsValid() && SimSubsystem->bSirenEnabled)
										? ECheckBoxState::Checked
										: ECheckBoxState::Unchecked;
								})
								.OnCheckStateChanged_Lambda([this](ECheckBoxState NewState)
								{
									if (SimSubsystem.IsValid())
									{
										SimSubsystem->SetSirenEnabled(NewState == ECheckBoxState::Checked);
									}
								})
								[
									SNew(STextBlock)
									.Text(FText::FromString(TEXT("  Warning siren")))
									.Font(TideFont(16))
									.ColorAndOpacity(TheWavesMenuStyle::PrimaryText)
								]
							]
						]

						// --- Graphics Quality ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						[
							MakeSectionHeader(TEXT("Graphics"))
						]
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 4.0f, 0.0f, 4.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(0.0f, 0.0f, 4.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Low"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ScalabilityTier == 0; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetScalabilityTier(0); })
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Balanced"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ScalabilityTier == 3; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetScalabilityTier(3); })
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("High"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ScalabilityTier == 1; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetScalabilityTier(1); })
							]
							+ SHorizontalBox::Slot().FillWidth(1.0f).Padding(4.0f, 0.0f, 0.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Ultra"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ScalabilityTier == 2; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetScalabilityTier(2); })
							]
						]

              ]
              +SVerticalBox::Slot().AutoHeight().Padding(0,20,0,0)
              [SNew(SHorizontalBox)
                +SHorizontalBox::Slot()[MakeActionButton(FText::FromString(bStartup?TEXT("Back"):TEXT("Quit")),[this]{
                    if(bStartup) Page=EPage::Scenario;
                    else ReturnToTitle.ExecuteIfBound();
                },InactiveBtn)]
                +SHorizontalBox::Slot()[MakeActionButton(FText::FromString(bStartup?TEXT("Enter world"):TEXT("Resume")),[this]{OnRequestClose.ExecuteIfBound();},ActiveBtn)]
              ]
            ]
          ]
        ]
    ];
}
FReply STheWavesMenuWidget::OnPreviewKeyDown(const FGeometry& MyGeometry, const FKeyEvent& InKeyEvent)
{
	const FKey Key = InKeyEvent.GetKey();
	if (InKeyEvent.IsRepeat()) return FReply::Handled();
	if (Page == EPage::Home && Key == EKeys::C)
	{
		Page = EPage::Controls;
		return FReply::Handled();
	}
	if (Page == EPage::Home && Key == EKeys::Q)
	{
		FPlatformMisc::RequestExit(false);
		return FReply::Handled();
	}
	if (Page == EPage::Scenario && (Key==EKeys::One || Key==EKeys::Two || Key==EKeys::Three))
	{
		if (SimSubsystem.IsValid())
			SimSubsystem->SetPerspective(Key==EKeys::One ? ETheWavesPerspective::Apartment :
				Key==EKeys::Two ? ETheWavesPerspective::Rooftop : ETheWavesPerspective::Ship);
		Page=EPage::Settings;
		return FReply::Handled();
	}
	if (Key == EKeys::Enter)
	{
		if (Page == EPage::Settings) OnRequestClose.ExecuteIfBound();
		else if (Page == EPage::Controls) Page=EPage::Home;
		else if (Page == EPage::Home) Page=EPage::Scenario;
		else Page=EPage::Settings;
		return FReply::Handled();
	}
	if (Page==EPage::Settings && SimSubsystem.IsValid())
	{
		if (Key==EKeys::G) { SimSubsystem->CycleScalabilityTier(); return FReply::Handled(); }
		if (Key==EKeys::F1) { SimSubsystem->CycleWeatherMode(); return FReply::Handled(); }
		if (Key==EKeys::F2) { SimSubsystem->CycleTimeOfDay(); return FReply::Handled(); }
		auto& Params=SimSubsystem->TsunamiParams;
		if (!SimSubsystem->bEventTriggered && (Key==EKeys::Z || Key==EKeys::X))
		{
			Params.CrestHeight=FMath::Clamp(Params.CrestHeight+(Key==EKeys::X ? 1. : -1.),10.,100.);
			Params.SurgeHeight=Params.CrestHeight*.84825;
			return FReply::Handled();
		}
		if (!SimSubsystem->bEventTriggered && (Key==EKeys::A || Key==EKeys::S))
		{
			Params.Speed=FMath::Clamp(Params.Speed+(Key==EKeys::S ? 1.25 : -1.25),12.5,37.5);
			return FReply::Handled();
		}
		if (Key==EKeys::V || Key==EKeys::B)
		{
			SimSubsystem->WaterClarity=FMath::Clamp(SimSubsystem->WaterClarity+(Key==EKeys::B ? .05f : -.05f),0.f,1.f);
			return FReply::Handled();
		}
		if (Key==EKeys::D && !SimSubsystem->bEventTriggered)
		{
			SimSubsystem->TriggerDelay=(SimSubsystem->TriggerDelay+5)%305;
			return FReply::Handled();
		}
	}
	if (Key == EKeys::Tab || Key == EKeys::Escape)
	{
		if (bStartup) Page = Page == EPage::Settings ? EPage::Scenario : EPage::Home;
		else OnRequestClose.ExecuteIfBound();
		return FReply::Handled();
	}
	return SCompoundWidget::OnPreviewKeyDown(MyGeometry, InKeyEvent);
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeSectionHeader(const FString& Title) const
{
	return SNew(STextBlock)
		.Text(FText::FromString(Title))
		.Font(TideFont(19,true))
		.ColorAndOpacity(TheWavesMenuStyle::AccentText);
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeToggleButton(
	const FString& Label,
	TFunction<bool()> IsActiveFn,
	TFunction<void()> OnClickedFn) const
{
    return TextChoice(FText::FromString(Label),IsActiveFn,OnClickedFn,false);
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeActionButton(TAttribute<FText> Label,TFunction<void()> Action,const FLinearColor& Colour) const
{
    return TextChoice(Label,[Colour]{return Colour!=TheWavesMenuStyle::InactiveBtn;},Action,true);
}

TSharedRef<SWidget> STheWavesMenuWidget::TextChoice(TAttribute<FText> Label,TFunction<bool()> Active,TFunction<void()> Action,bool Large) const
{
    auto Hover=MakeShared<bool>(false);
    auto Button=SNew(SButton)
        .ButtonStyle(&FCoreStyle::Get().GetWidgetStyle<FButtonStyle>("NoBorder"))
        .HAlign(HAlign_Center).VAlign(VAlign_Center).ContentPadding(FMargin(4,5))
        .OnHovered_Lambda([Hover]{*Hover=true;})
        .OnUnhovered_Lambda([Hover]{*Hover=false;})
        .OnClicked_Lambda([Action]{Action();return FReply::Handled();})
        [SNew(STextBlock).Text(Label).ShadowOffset(FVector2D(1,1))
            .Font_Lambda([this,Large]{return TideFont(Page==EPage::Settings?(Large?20:17):27);})
            .ColorAndOpacity_Lambda([this,Hover,Active]()->FSlateColor{
                if(*Hover) return FLinearColor(.29f,1.f,.90f);
                if(Page!=EPage::Settings) return TheWavesMenuStyle::PrimaryText;
                return Active()?TheWavesMenuStyle::AccentText:TheWavesMenuStyle::MutedText;
            })];
#if !UE_BUILD_SHIPPING
    if(!Label.IsBound() && (!ReviewButtons.Contains(Label.Get().ToString()) || (!bStartup && Label.Get().ToString()==TEXT("Quit"))))
        ReviewButtons.Add(Label.Get().ToString(),Button);
#endif
    return Button;
}
#if !UE_BUILD_SHIPPING
bool STheWavesMenuWidget::ReviewClick(const FString& Text)
{
    auto Button=ReviewButtons.FindRef(Text).Pin();
    if(!Button || Button->GetCachedGeometry().GetLocalSize().X<1) return false;
    Button->SimulateClick();
    return true;
}
#endif

TSharedRef<SWidget> STheWavesMenuWidget::MakeSliderRow(
	const FString& Label,
	TAttribute<FText> ValueTextAttr,
	TAttribute<float> ValueAttr,
	TFunction<void(float)> OnChangedFn,
	TAttribute<bool> IsEnabledAttr) const
{
	return SNew(SBox).HeightOverride(40).VAlign(VAlign_Center)[SNew(SHorizontalBox)
		.IsEnabled(IsEnabledAttr)
		+ SHorizontalBox::Slot()
		.AutoWidth()
		.VAlign(VAlign_Center)
		[
			SNew(SBox)
			.WidthOverride(152.0f)
			[
				SNew(STextBlock)
				.Text(FText::FromString(Label))
				.Font(TideFont(16))
				.ShadowOffset(FVector2D(1,2))
                .ColorAndOpacity(TheWavesMenuStyle::PrimaryText)
			]
		]
		+ SHorizontalBox::Slot()
		.FillWidth(1.0f)
		.VAlign(VAlign_Center)
		.Padding(6.0f, 0.0f)
		[
			SNew(SSlider)
			.Value(ValueAttr)
			.MinValue(0.0f)
			.MaxValue(1.0f)
			.SliderBarColor(FLinearColor(0.24f, 0.34f, 0.42f, 1.0f))
			.SliderHandleColor(TheWavesMenuStyle::AccentText)
			.OnValueChanged_Lambda([OnChangedFn](float NewVal)
			{
				OnChangedFn(NewVal);
			})
		]
		+ SHorizontalBox::Slot()
		.AutoWidth()
		.VAlign(VAlign_Center)
		[
			SNew(SBox)
			.WidthOverride(108.0f)
			.HAlign(HAlign_Right)
			[
				SNew(STextBlock)
				.Text(ValueTextAttr)
				.Font(TideFont(16))
				.ColorAndOpacity(TheWavesMenuStyle::AccentText)
			]
		]];
}

FText STheWavesMenuWidget::GetTimeOfDayText() const
{
	const float Hours = SimSubsystem.IsValid() ? SimSubsystem->TimeOfDayHours : 18.0f;
	const int32 TotalMinutes = FMath::RoundToInt(FMath::Clamp(Hours, 0.0f, 23.99f) * 60.0f);
	const int32 HH = (TotalMinutes / 60) % 24;
	const int32 MM = TotalMinutes % 60;
	return FText::FromString(FString::Printf(TEXT("%02d:%02d"), HH, MM));
}

FText STheWavesMenuWidget::GetFpsText() const
{
	const float Fps = HudActor.IsValid() ? HudActor->GetSmoothedFps() : 60.0f;
	return FText::FromString(FString::Printf(TEXT("%.1f FPS"), Fps));
}

FText STheWavesMenuWidget::GetPhaseStatusText() const
{
	if (!SimSubsystem.IsValid())
	{
		return FText::GetEmpty();
	}
	return FText::FromString(FString::Printf(
		TEXT("%s  |  %s  |  t = %.1fs"),
		*SimSubsystem->GetPerspectiveDisplayName(),
		*SimSubsystem->GetCurrentPhaseString(),
		SimSubsystem->SimTime));
}

FText STheWavesMenuWidget::GetPauseButtonText() const
{
	const bool bPaused = SimSubsystem.IsValid() && SimSubsystem->bPaused;
	return FText::FromString(bPaused ? TEXT("Resume (P)") : TEXT("Pause (P)"));
}

FText STheWavesMenuWidget::GetPercentText(float Value) const
{
	return FText::FromString(FString::Printf(TEXT("%d%%"), FMath::RoundToInt(FMath::Clamp(Value, 0.0f, 1.0f) * 100.0f)));
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeWaveSlider(int32 Index)
{
	const TCHAR* Labels[] = {TEXT("Height"),TEXT("Speed"),TEXT("Trigger after"),TEXT("Water opacity"),TEXT("Breaking force")};
	auto Read = [this,Index]() -> float {
		auto* S = SimSubsystem.Get();
		if (!S) return 0.f;
		switch (Index)
		{
		case 0: return (S->TsunamiParams.CrestHeight-10.)/90.;
		case 1: return S->TsunamiParams.Speed/25.-.5;
		case 2: return S->TriggerDelay/300.f;
		case 3: return 1.f-S->WaterClarity;
        default: return S->TsunamiParams.Aggression;
		}
	};
	return MakeSliderRow(Labels[Index],TAttribute<FText>::CreateLambda([Read,Index]{
		const float V=Read();
		if (Index==2 && V==0) return FText::FromString(TEXT("Manual"));
		if(Index==1) return FText::FromString(FString::Printf(TEXT("%.2f m/s"),12.5+25*V));
        const int32 N=FMath::RoundToInt(Index==0 ? 10+90*V : Index==2 ? 300*V : 100*V);
		return FText::FromString(FString::FromInt(N)+(Index==0 ? TEXT(" m") : Index==2 ? TEXT(" s") : TEXT("%")));
	}),TAttribute<float>::CreateLambda(Read),[this,Index](float V){
		auto* S=SimSubsystem.Get();
		if (!S) return;
		auto& P=S->TsunamiParams;
		switch(Index)
		{
		case 0: P.CrestHeight=FMath::RoundToInt(10+90*V); P.SurgeHeight=P.CrestHeight*.84825; break;
		case 1: P.Speed=FMath::RoundToInt(50+100*V)*.25; break;
		case 2: S->TriggerDelay=5*FMath::RoundToInt(60*V); break;
		case 3: S->WaterClarity=1.f-V; break;
        default: P.Aggression=V;
		}
	},TAttribute<bool>::CreateLambda([this,Index]{return SimSubsystem.IsValid() && (Index==3 || !SimSubsystem->bEventTriggered);}));
}
