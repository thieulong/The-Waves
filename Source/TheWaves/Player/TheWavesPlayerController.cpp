#include "Player/TheWavesPlayerController.h"
#include "Engine/Engine.h"
#include "Framework/Application/SlateApplication.h"
#include "Engine/GameViewportClient.h"
#include "InputCoreTypes.h"
#include "InputKeyEventArgs.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerInput.h"
#include "HAL/FileManager.h"
#include "HAL/PlatformMisc.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Misc/Paths.h"
#include "Player/TheWavesCharacter.h"
#include "Ship/TheWavesTallShipActor.h"
#include "EngineUtils.h"
#include "Camera/CameraActor.h"
#include "Traffic/TheWavesTrafficManager.h"
#include "Water/TheWavesOceanActor.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/Material.h"
#include "TheWaves.h"
#include "UnrealClient.h"
#include "Simulation/TheWavesSimulationSubsystem.h"
#include "UI/STheWavesMenuWidget.h"
#include "UI/TheWavesHUD.h"
#include "Widgets/SWeakWidget.h"

void ATheWavesPlayerController::BeginPlay()
{
	Super::BeginPlay();

	bMenuOpen = false;
	FInputModeGameOnly InputMode;
	SetInputMode(InputMode);
	bShowMouseCursor = false;
#if !UE_BUILD_SHIPPING
	bVesselReview = FParse::Param(FCommandLine::Get(), TEXT("VesselReview"));
	if (bVesselReview || FParse::Param(FCommandLine::Get(), TEXT("WaterBench"))) return;
	bPlayabilityReview = FParse::Param(FCommandLine::Get(), TEXT("WavesPlayabilityReview"));
	if (bPlayabilityReview && !FParse::Param(FCommandLine::Get(), TEXT("ReviewStartMenu")))
	{
		return;
	}
#endif
	bStartScreen = true;
	if (auto* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->bConfiguring = true;
		Sim->SetScalabilityTier(3);
	}
	SetMenuOpen(true);
}

void ATheWavesPlayerController::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
	SetMenuOpen(false);
	Super::EndPlay(EndPlayReason);
}

void ATheWavesPlayerController::SetupInputComponent()
{
	Super::SetupInputComponent();
	if (!InputComponent)
	{
		return;
	}

	InputComponent->BindKey(EKeys::One, IE_Pressed, this, &ATheWavesPlayerController::OnSelectApartment);
	InputComponent->BindKey(EKeys::Two, IE_Pressed, this, &ATheWavesPlayerController::OnSelectRooftop);
	InputComponent->BindKey(EKeys::Three, IE_Pressed, this, &ATheWavesPlayerController::OnSelectShip);

	InputComponent->BindKey(EKeys::V, IE_Pressed, this, &ATheWavesPlayerController::ToggleVesselCamera);
	InputComponent->BindKey(EKeys::T, IE_Pressed, this, &ATheWavesPlayerController::OnTriggerTsunami);
	InputComponent->BindKey(EKeys::P, IE_Pressed, this, &ATheWavesPlayerController::OnTogglePause);
	InputComponent->BindKey(EKeys::R, IE_Pressed, this, &ATheWavesPlayerController::OnResetSimulation);

	InputComponent->BindKey(EKeys::LeftBracket, IE_Pressed, this, &ATheWavesPlayerController::OnSlowDownTime);
	InputComponent->BindKey(EKeys::RightBracket, IE_Pressed, this, &ATheWavesPlayerController::OnSpeedUpTime);

	InputComponent->BindKey(EKeys::F1, IE_Pressed, this, &ATheWavesPlayerController::OnCycleWeather);
	InputComponent->BindKey(EKeys::F2, IE_Pressed, this, &ATheWavesPlayerController::OnCycleTimeOfDay);
	InputComponent->BindKey(EKeys::M, IE_Pressed, this, &ATheWavesPlayerController::OnToggleSiren);
	InputComponent->BindKey(EKeys::G, IE_Pressed, this, &ATheWavesPlayerController::OnCycleScalability);
	InputComponent->BindKey(EKeys::F, IE_Pressed, this, &ATheWavesPlayerController::CaptureLook);
	InputComponent->BindKey(EKeys::LeftMouseButton, IE_Pressed, this, &ATheWavesPlayerController::CaptureLook);
	InputComponent->BindKey(EKeys::H, IE_Pressed, this, &ATheWavesPlayerController::OnToggleHUD);
	InputComponent->BindKey(EKeys::Tab, IE_Pressed, this, &ATheWavesPlayerController::OnToggleMenu);
	InputComponent->BindKey(EKeys::Escape, IE_Pressed, this, &ATheWavesPlayerController::OnToggleMenu);
}

void ATheWavesPlayerController::ToggleVesselCamera()
{
	const auto* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>();
	if (!Sim || Sim->ActivePerspective != ETheWavesPerspective::Ship || bMenuOpen || !GetPawn()) return;
	TActorIterator<ATheWavesTallShipActor> It(GetWorld());
	if (!It) return;
	SetViewTarget(GetViewTarget() == *It ? static_cast<AActor*>(GetPawn()) : static_cast<AActor*>(*It));
}

void ATheWavesPlayerController::OnSelectApartment()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->SetPerspective(ETheWavesPerspective::Apartment);
	}
}

void ATheWavesPlayerController::OnSelectRooftop()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->SetPerspective(ETheWavesPerspective::Rooftop);
	}
}

void ATheWavesPlayerController::OnSelectShip()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->SetPerspective(ETheWavesPerspective::Ship);
	}
}

void ATheWavesPlayerController::OnTriggerTsunami()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->TriggerTsunami();
	}
}

void ATheWavesPlayerController::OnTogglePause()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->TogglePause();
	}
}

void ATheWavesPlayerController::OnResetSimulation()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->ResetSimulation();
	}
}

void ATheWavesPlayerController::OnSlowDownTime()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->StepTimeScale(-1);
	}
}

void ATheWavesPlayerController::OnSpeedUpTime()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->StepTimeScale(+1);
	}
}

void ATheWavesPlayerController::OnCycleWeather()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->CycleWeatherMode();
	}
}

void ATheWavesPlayerController::OnCycleTimeOfDay()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->CycleTimeOfDay();
	}
}

void ATheWavesPlayerController::OnToggleSiren()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->ToggleSiren();
	}
}

void ATheWavesPlayerController::OnCycleScalability()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->CycleScalabilityTier();
	}
}

void ATheWavesPlayerController::OnToggleHUD()
{
	if (ATheWavesHUD* WavesHUD = Cast<ATheWavesHUD>(GetHUD()))
	{
		WavesHUD->ToggleHUDVisibility();
	}
}

void ATheWavesPlayerController::OnToggleMenu()
{
	ToggleMenu();
}

void ATheWavesPlayerController::ToggleMenu()
{
	SetMenuOpen(!bMenuOpen);
}

void ATheWavesPlayerController::SetMenuOpen(bool bOpen)
{
	if (bMenuOpen == bOpen)
	{
		return;
	}

	bMenuOpen = bOpen;

	if (bMenuOpen)
	{
		if (GEngine && GEngine->GameViewport)
		{
			UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
			ATheWavesHUD* WavesHUD = Cast<ATheWavesHUD>(GetHUD());

			MenuWidget = SNew(STheWavesMenuWidget)
				.Startup(bStartScreen)
                .ReturnToTitle_Lambda([this]{
                    SetMenuOpen(false);
                    bRestoreCapture=false;
                    bStartScreen=true;
                    auto* State=GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>();
                    State->bConfiguring=true;
                    State->ResetSimulation();
                    SetViewTarget(GetPawn());
                    SetMenuOpen(true);
                })
				.SimSubsystem(Sim)
				.HudActor(WavesHUD)
				.OnRequestClose_UObject(this, &ATheWavesPlayerController::ToggleMenu);

			MenuViewportContainer = SNew(SWeakWidget).PossiblyNullContent(MenuWidget.ToSharedRef());
			GEngine->GameViewport->AddViewportWidgetContent(MenuViewportContainer.ToSharedRef(), 50);
		}

		bShowMouseCursor = true;
		FInputModeUIOnly InputMode;
		if (MenuWidget.IsValid())
		{
			InputMode.SetWidgetToFocus(MenuWidget);
		}
		InputMode.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock);
		FlushPressedKeys();
		SetInputMode(InputMode);
	}
	else
	{
		if (GEngine && GEngine->GameViewport && MenuViewportContainer.IsValid())
		{
			GEngine->GameViewport->RemoveViewportWidgetContent(MenuViewportContainer.ToSharedRef());
		}
		MenuViewportContainer.Reset();
		MenuWidget.Reset();

		if (bStartScreen)
		{
			if (auto* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>()) Sim->bConfiguring = false;
			bStartScreen = false;
		}
		bRestoreCapture = true; // Slate releases the button capture after OnClicked.
	}
}

void ATheWavesPlayerController::CaptureLook()
{
	if (!bMenuOpen && GEngine && GEngine->GameViewport)
	{
		bShowMouseCursor = false;
		FInputModeGameOnly Game;
		Game.SetConsumeCaptureMouseDown(false);
		SetInputMode(Game);
		GEngine->GameViewport->SetMouseCaptureMode(EMouseCaptureMode::CapturePermanently_IncludingInitialMouseDown);
		GEngine->GameViewport->SetMouseLockMode(EMouseLockMode::LockOnCapture);
		FSlateApplication::Get().SetAllUserFocusToGameViewport();
	}
}


void ATheWavesPlayerController::PlayerTick(float DeltaTime)
{
	Super::PlayerTick(DeltaTime);
	if (bMenuOpen && MenuWidget.IsValid() && FSlateApplication::Get().IsActive()
		&& !MenuWidget->HasKeyboardFocus() && !MenuWidget->HasFocusedDescendants())
	{
		FSlateApplication::Get().SetKeyboardFocus(MenuWidget, EFocusCause::SetDirectly);
	}
	const bool bFocused = FSlateApplication::Get().IsActive();
	if (bFocused && !bHadFocus && !bMenuOpen) bRestoreCapture=true;
	bHadFocus=bFocused;
	if (!bMenuOpen && bFocused && GetPawn() && GetPawn()==GetViewTarget())
	{
		const float Yaw = float(IsInputKeyDown(EKeys::L))-float(IsInputKeyDown(EKeys::J));
		const float Pitch = float(IsInputKeyDown(EKeys::I))-float(IsInputKeyDown(EKeys::K));
		if (Yaw || Pitch)
		{
			FRotator Aim = GetControlRotation().GetNormalized();
			Aim.Yaw += 85.f*DeltaTime*Yaw;
			Aim.Pitch = FMath::Clamp(Aim.Pitch+60.*DeltaTime*Pitch,-85.,85.);
			SetControlRotation(Aim);
		}
	}
	if (bRestoreCapture)
	{
		bRestoreCapture = false;
		CaptureLook();
	}
	if (Cast<ATheWavesTallShipActor>(GetViewTarget()) && GetPawn())
	{
		const auto* State = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>();
		if (State && State->ActivePerspective != ETheWavesPerspective::Ship) SetViewTarget(GetPawn());
	}
#if !UE_BUILD_SHIPPING
	if (bVesselReview) { TickVesselReview(); return; }
	static const bool Bench = FParse::Param(FCommandLine::Get(), TEXT("WaterBench"));
	if (Bench)
	{
		auto* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>();
		if (!Sim || !GetPawn()) return;
		if (!bReviewHeading)
		{
			bReviewHeading = true;
			Sim->SetPerspective(ETheWavesPerspective::Rooftop);
			Sim->SetWeatherMode(ETheWavesWeatherMode::Rainy);
			Sim->SetTimeOfDayHours(15.f);
			Sim->TriggerTsunami();
			Sim->SimTime = 66.;
		}
		static FString Probe;
		static int32 ShotTicks = 0;
		if (Probe.IsEmpty() && FParse::Value(FCommandLine::Get(), TEXT("RenderProbe="), Probe))
		{
			int32 Count = 0;
			int32 Trees = 0;
			const bool Original = FParse::Param(FCommandLine::Get(), TEXT("OriginalTrees"));
			for (TActorIterator<AActor> It(GetWorld()); It; ++It)
			{
				TInlineComponentArray<UMeshComponent*> Parts(*It);
				for (UMeshComponent* Part : Parts)
				{
					const FString Name = Part->GetName();
					auto* SM = Cast<UStaticMeshComponent>(Part);
					const FString Asset = SM && SM->GetStaticMesh() ? SM->GetStaticMesh()->GetName() : FString();
					const bool Tree = Asset == TEXT("jacaranda_tree") || Asset == TEXT("island_tree_01") ||
						Asset == TEXT("island_tree_02") || Asset == TEXT("island_tree_03");
					if (Tree)
					{
						++Trees;
						if (Original) SM->SetForcedLodModel(1);
						UE_LOG(LogTemp, Display, TEXT("TreeAsset %s levels=%d forced=%d"), *Asset, SM->GetStaticMesh()->GetNumLODs(), Original);
					}
					const bool Tower = Asset.Contains(TEXT("Skyscraper"));
					if ((Probe == TEXT("rain") && Name == TEXT("RainCurtainMesh")) ||
						(Probe == TEXT("mist") && Name == TEXT("BreakingSprayInstances")) ||
						(Probe == TEXT("water") && Name == TEXT("OceanMesh")) ||
						((Probe == TEXT("trees") || Probe == TEXT("both")) && Tree) ||
						(Probe == TEXT("lamps") && Asset.StartsWith(TEXT("street_lamp_"))) ||
						(Probe == TEXT("city") && Tower))
					{
						Part->SetHiddenInGame(true);
						++Count;
					}
					if (Name == TEXT("OceanMesh") && (Probe == TEXT("shader") || Probe == TEXT("both")))
					{
						// Grid topology changes rebind the actor material as the crest moves.
						if (auto* Ocean = Cast<ATheWavesOceanActor>(Part->GetOwner()))
						{
							auto* DefaultSurface = UMaterial::GetDefaultMaterial(MD_Surface);
							Ocean->OceanMaterial = DefaultSurface;
							Part->SetMaterial(0, DefaultSurface);
							++Count;
						}
					}
					if (Tower && Probe == TEXT("windows"))
					{
						for (int32 Slot = 0; Slot < Part->GetNumMaterials(); ++Slot)
						{
							const auto* Mat = Part->GetMaterial(Slot);
							if (!Mat) continue;
							const FString M = Mat->GetName();
							if (!M.Contains(TEXT("Facade")) && !M.Contains(TEXT("CurtainWall"))) continue;
							Part->SetMaterial(Slot, UMaterial::GetDefaultMaterial(MD_Surface));
							++Count;
						}
					}
				}
			}
			UE_LOG(LogTemp, Display, TEXT("RenderProbe %s edits=%d trees=%d"), *Probe, Count, Trees);
		}
		if (ShotTicks || Sim->SimTime >= 82.)
		{
			if (Probe.IsEmpty()) { FPlatformMisc::RequestExit(false); return; }
			if (++ShotTicks == 1)
			{
				Sim->SetPaused(true);
				Sim->SimTime = 76.;
			}
			if (ShotTicks == 5)
			{
				const FString File = FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir() / TEXT("RenderProbe.png"));
				UE_LOG(LogTemp, Display, TEXT("RenderShot %s"), *File);
				FScreenshotRequest::RequestScreenshot(File, false, false);
			}
			const bool Views = FParse::Param(FCommandLine::Get(), TEXT("TreeViews"));
			if (Views && ShotTicks >= 10 && ShotTicks < 290)
			{
				const int32 View = (ShotTicks - 10) / 10;
				const int32 Frame = ShotTicks % 10;
				if (Frame == 0 && View < 4)
				{
					Sim->SimTime = View == 3 ? 245. : 2.;
					Sim->SetPerspective(View == 0 ? ETheWavesPerspective::Apartment :
						View == 1 ? ETheWavesPerspective::Rooftop : ETheWavesPerspective::Ship);
				}
				if (Frame == 0 && View >= 4)
                {
                    if(View==4) OnToggleHUD();
                    Sim->SimTime = View==18 ? 72.6 : View==19 ? 74.0 : View==20 ? 47. : View==21 ? 81.4 : View==8 ? 74. : View==9 ? 82. : View==12 ? 65. : View==13 ? 74. : 2.;
                    Sim->SetPerspective(View==4 || View==13 || (View>=7 && View<=9) ? ETheWavesPerspective::Rooftop : ETheWavesPerspective::Apartment);
                    Sim->SetWeatherMode(ETheWavesWeatherMode::Clear);
                    const FVector Eyes[] = {{12650,10460,3550},{-3860,-4180,350},{350,-1900,2400},{12600,9800,3550},{12600,9600,3550},{12600,9600,3550},{-3190,-7670,360},{-3610,-4650,291},{-34700,-46500,5400},{12600,9600,3550},{6000,4000,66000},{1850,-2100,2360},{12650,11350,3580},{500,-450,3470},{-2780,-1950,3250},{-2780,-1950,3250},{2680,-55200,12300},{12700,11500,5050},{12600,10500,3550},{-50,0,3480}};
                    const FVector Targets[] = {{12035,10760,3460},{-3290,-9000,470},{-1520,-8650,340},{4000,-18000,2500},{4000,-18000,2750},{9000,-11000,3900},{-3050,-10800,420},{-4170,-5200,300},{-29000,-53400,3720},{4000,-18000,2750},{6000,3999,0},{0,0,1670},{21200,26600,850},{11000,4400,800},{-3380,-13300,480},{-3380,-13300,480},{-8300,-74000,1800},{2050,-4500,2500},{13140,10920,3520},{-290,0,3480}};
                    if(View>=14) Sim->SetTimeOfDayHours(14.f);
                    if(View==12)
                    {
                        Sim->SetTimeOfDayHours(17.7f);
                        Sim->SetWeatherMode(ETheWavesWeatherMode::Rainy);
                    }
                    if(View==13)
                    {
                        Sim->SetTimeOfDayHours(17.f);
                        Sim->TsunamiParams.CrestHeight=64.;
                        Sim->TsunamiParams.SurgeHeight=54.288;
                        Sim->SimTime=73.6;
                    }
                    if(View==14) {Sim->TsunamiParams.CrestHeight=40.;Sim->TsunamiParams.SurgeHeight=33.93;}
                    if(View>=24) Sim->SetTimeOfDayHours(15.f);
                    const FVector Eye=View>=24 ? FVector(145,-144,3468) : Eyes[View-4];
                    auto* Cam=GetWorld()->SpawnActor<ACameraActor>(Eye,(View>=24?FRotator(-72.,90.,0.):(Targets[View-4]-Eye).Rotation()));
                    SetViewTarget(Cam);
                }
                if (Frame == 2 && View < 2) SetControlRotation(FRotator(View == 0 ? -22. : -6., -90., 0.));
				if (Frame == 7)
				{
					const FString File = FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir() / FString::Printf(TEXT("TreeView%d.png"), View));
					FScreenshotRequest::RequestScreenshot(File, false, false);
				}
			}
			if (ShotTicks >= (Views ? 290 : 10)) FPlatformMisc::RequestExit(false);
		}
	}
	if (bPlayabilityReview)
	{
		TickPlayabilityReview(DeltaTime);
	}
#endif
}

#if !UE_BUILD_SHIPPING
void ATheWavesPlayerController::TickPlayabilityReview(float DeltaTime)
{
	auto* Observer = Cast<ATheWavesCharacter>(GetPawn());
	auto* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>();
	if (!Observer || !Sim)
	{
		return;
	}

	struct FReviewStop
	{
		const TCHAR* Name;
		ETheWavesPerspective Location;
		double EventAge;
		float WalkSeconds;
	};
	static const FReviewStop Stops[] = {
		{TEXT("apartment"), ETheWavesPerspective::Apartment, -1.0, 0.70f},
		{TEXT("roof"), ETheWavesPerspective::Rooftop, -1.0, 0.70f},
		{TEXT("ship"), ETheWavesPerspective::Ship, -1.0, 0.85f},
		{TEXT("coast"), ETheWavesPerspective::Rooftop, 49.0, 0.70f},
		{TEXT("approach"), ETheWavesPerspective::Rooftop, 70.0, 0.70f},
		{TEXT("roof-crest"), ETheWavesPerspective::Rooftop, 83.0, 4.8f},
		{TEXT("ship-crest"), ETheWavesPerspective::Ship, 56.9, 1.75f},
	};
	const auto& Stop = Stops[ReviewCase];
	ReviewSeconds += DeltaTime;
	if (bMenuOpen)
	{
		static int MenuStep=0;
        if (ReviewSeconds >= (MenuStep==0?2.f:.55f) && !bReviewHeading)
		{
			const FString MenuPath = FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir() / TEXT("PlayabilityReview"));
			IFileManager::Get().MakeDirectory(*MenuPath, true);
			const TCHAR* Files[]={TEXT("start.png"),TEXT("controls.png"),TEXT("back.png"),TEXT("locations.png"),TEXT("settings.png"),TEXT("weather.png"),TEXT("playback.png"),TEXT("ingame.png"),TEXT("returned.png")};
            FScreenshotRequest::RequestScreenshot(MenuPath / Files[MenuStep], true, false);
			ReviewSeconds = 0;
			bReviewHeading = true;
		}
		else if (bReviewHeading && ReviewSeconds > 0.4f)
		{
			if(MenuStep<8)
            {
                const TCHAR* Choices[]={TEXT("Controls"),TEXT("Back"),TEXT("Start"),TEXT("Apartment"),TEXT("Weather"),TEXT("Playback & graphics"),TEXT("Enter world"),TEXT("Quit")};
                const auto Current=MenuWidget;
                bool OK=Current->ReviewClick(Choices[MenuStep]);
                if(MenuStep==6 && !bMenuOpen) SetMenuOpen(true);
                if(!OK || !bMenuOpen || (MenuStep==7 && !bStartScreen))
                {
                    UE_LOG(LogTemp,Error,TEXT("Menu regression at %s"),Choices[MenuStep]);
                    FPlatformMisc::RequestExit(false);
                    return;
                }
                UE_LOG(LogTemp,Display,TEXT("Menu click PASS %s"),Choices[MenuStep]);
                ++MenuStep;
            }
            else SetMenuOpen(false);
            bReviewHeading = false;
			ReviewSeconds = 0;
		}
		return;
	}
	if (!bReviewHeading)
	{
		bReviewHeading = true;
		Sim->ResetSimulation();
		if (Sim->ActivePerspective == Stop.Location)
		{
			Observer->MoveToPerspective(Stop.Location);
		}
		else
		{
			Sim->SetPerspective(Stop.Location);
		}
		const FString View(Stop.Name);
		Sim->SetTimeOfDayHours(View == TEXT("roof-crest") ? 20.0f : 15.0f);
		Sim->SetWeatherMode(ETheWavesWeatherMode::Clear);
		if (View == TEXT("apartment") || View == TEXT("approach"))
		{
			Sim->SetWeatherMode(ETheWavesWeatherMode::Rainy);
			Sim->SetRainIntensity(0.55f);
			Sim->SetWindStrength(0.42f);
		}
		else if (View == TEXT("roof-crest"))
		{
			Sim->SetWeatherMode(ETheWavesWeatherMode::Severe);
		}
		else if (View == TEXT("ship-crest"))
		{
			Sim->SetWeatherMode(ETheWavesWeatherMode::Windy);
		}
		if (Stop.EventAge >= 0.0)
		{
			Sim->TriggerTsunami();
			Sim->SimTime = Stop.EventAge;
		}
		return;
	}

	if (ReviewCase == 0 && ReviewSeconds > .35f && MouseCheck == 0)
	{
		MouseStart=GetControlRotation();
		InputKey(FInputKeyEventArgs::CreateSimulated(EKeys::MouseX,IE_Axis,35.f,1));
		InputKey(FInputKeyEventArgs::CreateSimulated(EKeys::MouseY,IE_Axis,20.f,1));
		MouseCheck=1;
	}
	if (ReviewCase==0 && ReviewSeconds>.7f && MouseCheck==1)
	{
		const auto Change=(GetControlRotation()-MouseStart).GetNormalized();
		const bool Moved=FMath::Abs(Change.Yaw)>.1 && FMath::Abs(Change.Pitch)>.1;
		UE_LOG(LogTheWaves,Display,TEXT("MouseAxes %s yaw=%.2f pitch=%.2f"),Moved?TEXT("PASS"):TEXT("FAIL"),Change.Yaw,Change.Pitch);
		bReviewFailed |= !Moved;
		SetControlRotation(MouseStart);
		MouseCheck=2;
	}
	const bool bShip = Stop.Location == ETheWavesPerspective::Ship;
	ATheWavesTallShipActor* Vessel = nullptr;
	if (bShip)
	{
		TActorIterator<ATheWavesTallShipActor> VesselIt(GetWorld());
		if (VesselIt)
		{
			Vessel = *VesselIt;
		}
	}
	const FVector Position = Observer->GetActorLocation();
	const FVector WalkPosition = Vessel ? Vessel->GetActorTransform().InverseTransformPosition(Position) : Position;

	if (ReviewSeconds > 1.5f && ReviewStart.IsZero())
	{
		FString FloorReport;
		bReviewFailed |= !Observer->VerifyMovementCheck(FloorReport);
		UE_LOG(LogTheWaves, Display, TEXT("[WavesReviewFloor] %s %s"), Stop.Name, *FloorReport);
		ReviewStart = WalkPosition;
		FString Output = FPaths::ProjectSavedDir() / TEXT("PlayabilityReview");
		FParse::Value(FCommandLine::Get(), TEXT("WavesReviewDir="), Output);
		Output = FPaths::ConvertRelativePathToFull(Output);
		IFileManager::Get().MakeDirectory(*Output, true);
		if (ReviewCase == 0)
		{
			UE_LOG(LogTheWaves, Display, TEXT("[WavesReview] Screenshot directory: %s"), *Output);
		}
		FScreenshotRequest::RequestScreenshot(Output / FString(Stop.Name).Append(TEXT(".png")), false, false);
		InputKey(FInputKeyEventArgs::CreateSimulated(EKeys::W, IE_Pressed, 1.0f));
		return;
	}
	if (!ReviewStart.IsZero() && ReviewSeconds > 1.5f + Stop.WalkSeconds)
	{
		InputKey(FInputKeyEventArgs::CreateSimulated(EKeys::W, IE_Released, 0.0f));
		const double WalkCm = FVector::Dist2D(ReviewStart, WalkPosition);
		const double RoofX = FTheWavesTsunamiMath::RooftopSiteX * 100.0;
		const double RoofY = FTheWavesTsunamiMath::RooftopSiteZ * 100.0;
		const double DeckEye = Vessel
			? Vessel->GetActorTransform().InverseTransformPosition(Observer->GetEyeWorldLocationUE()).Z
			: 0.0;
		const bool bShipSafe = !bShip || (Vessel && DeckEye > 130.0 && DeckEye < 210.0);
		const bool bWithinRoof = Stop.Location != ETheWavesPerspective::Rooftop
			|| (FMath::Abs(Position.X - RoofX) < 820.0 && FMath::Abs(Position.Y - RoofY) < 1000.0);
		const bool bPassed = WalkCm > 45.0 && bWithinRoof && bShipSafe
			&& Observer->GetCharacterMovement()->IsMovingOnGround();
		bReviewFailed |= !bPassed;
		UE_LOG(LogTheWaves, Display, TEXT("[WavesReview] %s %s movement=%.1fcm grounded=%d withinRoof=%d deckEye=%.1fcm simTime=%.2f"),
			Stop.Name, bPassed ? TEXT("PASS") : TEXT("FAIL"), WalkCm,
			Observer->GetCharacterMovement()->IsMovingOnGround(), bWithinRoof, DeckEye, Sim->SimTime);
		ReviewStart = FVector::ZeroVector;
		ReviewSeconds = 0.0f;
		bReviewHeading = false;
		if (++ReviewCase == UE_ARRAY_COUNT(Stops))
		{
			bPlayabilityReview = false;
			UE_LOG(LogTheWaves, Display, TEXT("[WavesReview] RESULT %s"), bReviewFailed ? TEXT("FAIL") : TEXT("PASS"));
			FPlatformMisc::RequestExit(false);
		}
	}
}
#endif
