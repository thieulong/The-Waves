#include "UI/STheWavesMenuWidget.h"

#include "Styling/CoreStyle.h"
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
	static const FLinearColor PanelBorder(0.35f, 0.78f, 0.78f, 0.42f);
	static const FLinearColor PanelBg(0.03f, 0.05f, 0.08f, 0.92f);
	static const FLinearColor CardBg(0.06f, 0.09f, 0.13f, 0.85f);
	static const FLinearColor ActiveBtn(0.16f, 0.56f, 0.58f, 0.95f);
	static const FLinearColor InactiveBtn(0.11f, 0.15f, 0.20f, 0.90f);
	static const FLinearColor TriggerBtn(0.68f, 0.22f, 0.18f, 0.95f);
	static const FLinearColor AccentText(0.56f, 0.90f, 0.88f, 1.0f);
	static const FLinearColor PrimaryText(0.93f, 0.96f, 0.98f, 1.0f);
	static const FLinearColor MutedText(0.68f, 0.76f, 0.82f, 0.95f);
}

void STheWavesMenuWidget::Construct(const FArguments& InArgs)
{
	SimSubsystem = InArgs._SimSubsystem;
	HudActor = InArgs._HudActor;
	OnRequestClose = InArgs._OnRequestClose;

	bStartup = InArgs._Startup;
	Page = bStartup ? EPage::Home : EPage::Settings;
	using namespace TheWavesMenuStyle;
	const FSlateBrush* WhiteBrush = FCoreStyle::Get().GetBrush("WhiteBrush");
	auto Front = SNew(SVerticalBox);
	Front->AddSlot().AutoHeight().Padding(0,0,0,12)
	[
		SNew(STextBlock).Text(FText::FromString(TEXT("THE WAVES")))
		.Font(FCoreStyle::GetDefaultFontStyle("Bold", 32)).ColorAndOpacity(PrimaryText)
	];
	auto Show = [this](EPage P){ return Page == P ? EVisibility::Visible : EVisibility::Collapsed; };
	auto Button = [&](EPage P, const TCHAR* Title, TFunction<void()> Action, FLinearColor Colour)
	{
		Front->AddSlot().AutoHeight()
		[
			SNew(SBox).Visibility_Lambda([Show,P]{return Show(P);}).Padding(FMargin(0,4)).HeightOverride(48)
			[ MakeActionButton(FText::FromString(Title), Action, Colour) ]
		];
	};
	Button(EPage::Home,TEXT("Start   /   Enter"),[this]{Page=EPage::Scenario;},ActiveBtn);
	Button(EPage::Home,TEXT("Controls   /   C"),[this]{Page=EPage::Controls;},InactiveBtn);
	Button(EPage::Home,TEXT("Quit   /   Q"),[]{FPlatformMisc::RequestExit(false);},InactiveBtn);
	Front->AddSlot().AutoHeight()
	[
		SNew(STextBlock).Visibility_Lambda([Show]{return Show(EPage::Controls);})
		.Font(FCoreStyle::GetDefaultFontStyle("Regular",13)).ColorAndOpacity(PrimaryText)
		.Text(FText::FromString(TEXT("WASD     Walk      /      Mouse     Look\nF   Recapture mouse      I J K L   Look\n\n1   Apartment      2   Rooftop      3   Tall ship\nV   Deck or exterior camera\n\nT   Trigger tsunami      R   Reset and re-arm\nP   Pause simulation      H   Statistics\n[  ]   Simulation speed      M   Siren\nG   Graphics      F1   Weather      F2   Time\nTab or Esc   Settings / resume\n")))
	];
	Front->AddSlot().AutoHeight()[SNew(STextBlock).Visibility_Lambda([Show]{return Show(EPage::Scenario);})
		.Text(FText::FromString(TEXT("CHOOSE A SCENARIO"))).ColorAndOpacity(AccentText)];
	auto Scenario = [&](const TCHAR* Name, ETheWavesPerspective Place)
	{
		Button(EPage::Scenario,Name,[this,Place]{
			if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(Place);
			Page=EPage::Settings;
		},ActiveBtn);
	};
	Scenario(TEXT("1    Apartment"),ETheWavesPerspective::Apartment);
	Scenario(TEXT("2    Rooftop"),ETheWavesPerspective::Rooftop);
	Scenario(TEXT("3    Tall ship"),ETheWavesPerspective::Ship);
	for (auto P : {EPage::Scenario,EPage::Controls})
		Button(P,TEXT("Back"),[this]{Page=EPage::Home;},InactiveBtn);

	ChildSlot
	[
		SNew(SBorder)
		.BorderImage(WhiteBrush)
		.BorderBackgroundColor(TheWavesMenuStyle::BackdropScrim)
		.HAlign(HAlign_Center)
		.VAlign(VAlign_Center)
		[
			// Outer luminous border
			SNew(SBorder)
			.BorderImage(WhiteBrush)
			.BorderBackgroundColor(TheWavesMenuStyle::PanelBorder)
			.Padding(FMargin(1.5f))
			[
				// Inner dark-glass panel
				SNew(SBorder)
				.BorderImage(WhiteBrush)
				.BorderBackgroundColor(TheWavesMenuStyle::PanelBg)
				.Padding(FMargin(22.0f, 18.0f))
				[
					SNew(SBox)
					.WidthOverride(500.0f)
					[
						SNew(SVerticalBox)
						+ SVerticalBox::Slot().AutoHeight()
						[ SNew(SBox).Visibility_Lambda([this]{return Page==EPage::Settings ? EVisibility::Collapsed : EVisibility::Visible;})[Front] ]
						+ SVerticalBox::Slot().AutoHeight()
						[ SNew(SBox).Visibility_Lambda([this]{return bStartup && Page==EPage::Settings ? EVisibility::Visible : EVisibility::Collapsed;})
						  [MakeActionButton(FText::FromString(TEXT("Back to scenarios")),[this]{Page=EPage::Scenario;},InactiveBtn)] ]
						+ SVerticalBox::Slot().FillHeight(1)
						[ SNew(SScrollBox).Visibility_Lambda([Show]{return Show(EPage::Settings);})
                        + SScrollBox::Slot()
                        [
                        SNew(SVerticalBox)

						// --- Header Row ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 0.0f, 0.0f, 12.0f)
						[
							SNew(SHorizontalBox)
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.VAlign(VAlign_Center)
							[
								SNew(SVerticalBox)
								+ SVerticalBox::Slot()
								.AutoHeight()
								[
									SNew(STextBlock)
									.Text(FText::FromString(TEXT("THE WAVES")))
									.Font(FCoreStyle::GetDefaultFontStyle("Bold", 18))
									.ColorAndOpacity(TheWavesMenuStyle::AccentText)
								]
								+ SVerticalBox::Slot()
								.AutoHeight()
								[
									SNew(STextBlock)
									.Text(this, &STheWavesMenuWidget::GetPhaseStatusText)
									.Font(FCoreStyle::GetDefaultFontStyle("Regular", 10))
									.ColorAndOpacity(TheWavesMenuStyle::MutedText)
								]
							]
							+ SHorizontalBox::Slot()
							.AutoWidth()
							.VAlign(VAlign_Center)
							.Padding(8.0f, 0.0f)
							[
								SNew(STextBlock)
								.Text(this, &STheWavesMenuWidget::GetFpsText)
								.Font(FCoreStyle::GetDefaultFontStyle("Bold", 11))
								.ColorAndOpacity(TheWavesMenuStyle::AccentText)
							]
							+ SHorizontalBox::Slot()
							.AutoWidth()
							.VAlign(VAlign_Center)
							[
								MakeActionButton(
									FText::FromString(bStartup ? TEXT("Enter world  /  Enter") : TEXT("Resume")),
									[this]() { OnRequestClose.ExecuteIfBound(); },
									TheWavesMenuStyle::ActiveBtn)
							]
						]

						// --- Perspectives ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						[
							MakeSectionHeader(TEXT("PERSPECTIVE"))
						]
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
									TEXT("Apartment (1)"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ActivePerspective == ETheWavesPerspective::Apartment; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(ETheWavesPerspective::Apartment); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(2.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Kowloon Rooftop (2)"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ActivePerspective == ETheWavesPerspective::Rooftop; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(ETheWavesPerspective::Rooftop); })
							]
							+ SHorizontalBox::Slot()
							.FillWidth(1.0f)
							.Padding(4.0f, 0.0f, 0.0f, 0.0f)
							[
								MakeToggleButton(
									TEXT("Tall Ship (3)"),
									[this]() { return SimSubsystem.IsValid() && SimSubsystem->ActivePerspective == ETheWavesPerspective::Ship; },
									[this]() { if (SimSubsystem.IsValid()) SimSubsystem->SetPerspective(ETheWavesPerspective::Ship); })
							]
						]

						+ SVerticalBox::Slot().AutoHeight()[MakeSectionHeader(TEXT("WAVE  /  INTENSITY CONTROLS FRONT SPEED"))]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(0)]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(1)]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(2)]
						+ SVerticalBox::Slot().AutoHeight()[MakeWaveSlider(3)]
						// --- Continuous 24h Time of Day ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						[
							MakeSectionHeader(TEXT("TIME OF DAY (24-HOUR)"))
						]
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
							MakeSectionHeader(TEXT("WEATHER"))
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

						// --- Tsunami Controls ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						[
							MakeSectionHeader(TEXT("TSUNAMI CONTROLS"))
						]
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
									FText::FromString(TEXT("Trigger Tsunami (T)")),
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
									FText::FromString(TEXT("Reset Event (R)")),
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
								.Text(FText::FromString(TEXT("Speed")))
								.Font(FCoreStyle::GetDefaultFontStyle("Regular", 10))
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
									.Text(FText::FromString(TEXT("  Tsunami Warning Siren On/Off (M)")))
									.Font(FCoreStyle::GetDefaultFontStyle("Regular", 10))
									.ColorAndOpacity(TheWavesMenuStyle::PrimaryText)
								]
							]
						]

						// --- Graphics Quality ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						[
							MakeSectionHeader(TEXT("GRAPHICS QUALITY"))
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

						// --- Footer Hint ---
						+ SVerticalBox::Slot()
						.AutoHeight()
						.Padding(0.0f, 10.0f, 0.0f, 0.0f)
						.HAlign(HAlign_Center)
						[
							SNew(STextBlock)
							.Text(FText::FromString(TEXT("WASD / Arrow Keys: Move  |  Mouse: Look  |  Tab / Esc: Close Menu")))
							.Font(FCoreStyle::GetDefaultFontStyle("Regular", 9))
							.ColorAndOpacity(TheWavesMenuStyle::MutedText)
                        ]
                        ]
                    ]
                ]
            ]
        ]
    ]];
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
			Params.CrestHeight=FMath::Clamp(Params.CrestHeight+(Key==EKeys::X ? 1. : -1.),10.,50.);
			Params.SurgeHeight=Params.CrestHeight*33.93/40.;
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
		.Font(FCoreStyle::GetDefaultFontStyle("Bold", 9))
		.ColorAndOpacity(TheWavesMenuStyle::AccentText);
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeToggleButton(
	const FString& Label,
	TFunction<bool()> IsActiveFn,
	TFunction<void()> OnClickedFn) const
{
	const FSlateBrush* WhiteBrush = FCoreStyle::Get().GetBrush("WhiteBrush");

	return SNew(SButton)
		.ClickMethod(EButtonClickMethod::MouseDown)
		.ButtonStyle(&FCoreStyle::Get().GetWidgetStyle<FButtonStyle>("NoBorder"))
		.ContentPadding(FMargin(0.0f))
		.OnClicked_Lambda([OnClickedFn]() -> FReply
		{
			OnClickedFn();
			return FReply::Handled();
		})
		[
			SNew(SBorder)
			.BorderImage(WhiteBrush)
			.BorderBackgroundColor_Lambda([IsActiveFn]() -> FSlateColor
			{
				return FSlateColor(IsActiveFn() ? TheWavesMenuStyle::ActiveBtn : TheWavesMenuStyle::InactiveBtn);
			})
			.Padding(FMargin(8.0f, 6.0f))
			.HAlign(HAlign_Center)
			.VAlign(VAlign_Center)
			[
				SNew(STextBlock)
				.Text(FText::FromString(Label))
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", 10))
				.ColorAndOpacity(TheWavesMenuStyle::PrimaryText)
			]
		];
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeActionButton(
	TAttribute<FText> LabelAttr,
	TFunction<void()> OnClickedFn,
	const FLinearColor& AccentBg) const
{
	const FSlateBrush* WhiteBrush = FCoreStyle::Get().GetBrush("WhiteBrush");

	return SNew(SButton)
		.ClickMethod(EButtonClickMethod::MouseDown)
		.ButtonStyle(&FCoreStyle::Get().GetWidgetStyle<FButtonStyle>("NoBorder"))
		.ContentPadding(FMargin(0.0f))
		.OnClicked_Lambda([OnClickedFn]() -> FReply
		{
			OnClickedFn();
			return FReply::Handled();
		})
		[
			SNew(SBorder)
			.BorderImage(WhiteBrush)
			.BorderBackgroundColor(AccentBg)
			.Padding(FMargin(10.0f, 6.0f))
			.HAlign(HAlign_Center)
			.VAlign(VAlign_Center)
			[
				SNew(STextBlock)
				.Text(LabelAttr)
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", 10))
				.ColorAndOpacity(TheWavesMenuStyle::PrimaryText)
			]
		];
}

TSharedRef<SWidget> STheWavesMenuWidget::MakeSliderRow(
	const FString& Label,
	TAttribute<FText> ValueTextAttr,
	TAttribute<float> ValueAttr,
	TFunction<void(float)> OnChangedFn,
	TAttribute<bool> IsEnabledAttr) const
{
	return SNew(SHorizontalBox)
		.IsEnabled(IsEnabledAttr)
		+ SHorizontalBox::Slot()
		.AutoWidth()
		.VAlign(VAlign_Center)
		[
			SNew(SBox)
			.WidthOverride(110.0f)
			[
				SNew(STextBlock)
				.Text(FText::FromString(Label))
				.Font(FCoreStyle::GetDefaultFontStyle("Regular", 10))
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
			.WidthOverride(52.0f)
			.HAlign(HAlign_Right)
			[
				SNew(STextBlock)
				.Text(ValueTextAttr)
				.Font(FCoreStyle::GetDefaultFontStyle("Bold", 10))
				.ColorAndOpacity(TheWavesMenuStyle::AccentText)
			]
		];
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
	const TCHAR* Labels[] = {TEXT("Height  (Z/X)"),TEXT("Intensity  (A/S)"),TEXT("Trigger after (D)"),TEXT("Clarity  (V/B)")};
	auto Read = [this,Index]() -> float {
		auto* S = SimSubsystem.Get();
		if (!S) return 0.f;
		switch (Index)
		{
		case 0: return (S->TsunamiParams.CrestHeight-10.)/40.;
		case 1: return S->TsunamiParams.Speed/25.-.5;
		case 2: return S->TriggerDelay/300.f;
		default: return S->WaterClarity;
		}
	};
	return MakeSliderRow(Labels[Index],TAttribute<FText>::CreateLambda([Read,Index]{
		const float V=Read();
		if (Index==2 && V==0) return FText::FromString(TEXT("Manual"));
		const int32 N=FMath::RoundToInt(Index==0 ? 10+40*V : Index==1 ? 50+100*V : Index==2 ? 300*V : 100*V);
		return FText::FromString(FString::FromInt(N)+(Index==0 ? TEXT(" m") : Index==2 ? TEXT(" s") : TEXT("%")));
	}),TAttribute<float>::CreateLambda(Read),[this,Index](float V){
		auto* S=SimSubsystem.Get();
		if (!S) return;
		auto& P=S->TsunamiParams;
		switch(Index)
		{
		case 0: P.CrestHeight=FMath::RoundToInt(10+40*V); P.SurgeHeight=P.CrestHeight*33.93/40.; break;
		case 1: P.Speed=FMath::RoundToInt(50+100*V)*.25; break;
		case 2: S->TriggerDelay=5*FMath::RoundToInt(60*V); break;
		default: S->WaterClarity=V;
		}
	},TAttribute<bool>::CreateLambda([this,Index]{return SimSubsystem.IsValid() && (Index==3 || !SimSubsystem->bEventTriggered);}));
}
