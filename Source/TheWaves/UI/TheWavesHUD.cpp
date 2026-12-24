#include "UI/TheWavesHUD.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "GameFramework/PlayerController.h"
#include "Player/TheWavesPlayerController.h"
#include "Simulation/TheWavesSimulationSubsystem.h"

ATheWavesHUD::ATheWavesHUD()
{
	bHudVisible = true;
}

void ATheWavesHUD::ToggleHUDVisibility()
{
	bHudVisible = !bHudVisible;
}

void ATheWavesHUD::DrawHUD()
{
	Super::DrawHUD();

	if (GetWorld())
	{
		const float DeltaSec = FMath::Max(GetWorld()->GetDeltaSeconds(), 1e-4f);
		const float InstantFps = 1.0f / DeltaSec;
		SmoothedFps = FMath::Lerp(SmoothedFps, InstantFps, 0.08f);
	}

	if (!bHudVisible || !Canvas)
	{
		return;
	}

	if (const ATheWavesPlayerController* WavesPC = Cast<ATheWavesPlayerController>(GetOwningPlayerController()))
	{
		if (WavesPC->IsMenuOpen())
		{
			return;
		}
	}

	const UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim)
	{
		return;
	}

	UFont* Font = GEngine ? GEngine->GetSmallFont() : nullptr;
	if (!Font)
	{
		return;
	}

	FVector ObserverLoc = FVector::ZeroVector;
	if (const APlayerController* PC = GetOwningPlayerController())
	{
		if (const APawn* Pawn = PC->GetPawn())
		{
			ObserverLoc = Pawn->GetActorLocation();
		}
	}

	const float LocalWaveMeters = Sim->GetWaveElevationMetersAtUE(ObserverLoc);
	const int32 HoursInt = FMath::FloorToInt(Sim->TimeOfDayHours) % 24;
	const int32 MinsInt = FMath::FloorToInt((Sim->TimeOfDayHours - FMath::FloorToFloat(Sim->TimeOfDayHours)) * 60.0f);

	const FString TitleLine = FString::Printf(TEXT("The Waves     /     %s"), *Sim->GetPerspectiveDisplayName());
	const FString PhaseLine = FString::Printf(TEXT("%s    ·    %.1f s (%.0fx%s)"),
		*Sim->GetCurrentPhaseString(),
		Sim->SimTime,
		Sim->TimeScale,
		Sim->bPaused ? TEXT(" PAUSED") : TEXT(""));
	const FString WaveLine = FString::Printf(TEXT("Water   %+.1f m     ·     Crest   %.0f m"),
		LocalWaveMeters,
		Sim->GetCrestFrontUEY() * 0.01);
	const FString EnvLine = FString::Printf(TEXT("Time: %02d:%02d  |  Weather: %s  |  Siren: %s"),
		HoursInt, MinsInt,
		*Sim->GetWeatherDisplayName(),
		Sim->bSirenEnabled ? TEXT("ON") : TEXT("OFF"));
	const FString PerfLine = FString::Printf(TEXT("Preset: %s  |  %.1f FPS"),
		*Sim->GetScalabilityDisplayName(),
		SmoothedFps);

	// Top-left status card
	const float BoxX = 24.0f;
	const float BoxY = 22.0f;
	const float BoxW = 430.0f;
	const float BoxH = 118.0f;

	DrawRect(FLinearColor(0.024f, 0.032f, 0.049f, 0.73f), BoxX, BoxY, BoxW, BoxH);

	const FLinearColor AccentColor(0.56f, 0.88f, 0.85f, 1.0f);
	const FLinearColor TextColor(0.92f, 0.95f, 0.97f, 0.95f);
	const FLinearColor SubtleColor(0.70f, 0.78f, 0.82f, 0.90f);

	DrawRect(FLinearColor(1.f,.58f,.26f,.94f),BoxX,BoxY,3,BoxH);
	DrawText(TitleLine, FLinearColor(1.f,.78f,.53f), BoxX + 14.0f, BoxY + 10.0f, Font, 1.15f);
	DrawText(PhaseLine, TextColor,   BoxX + 14.0f, BoxY + 32.0f, Font, 1.0f);
	DrawText(WaveLine,  TextColor,   BoxX + 14.0f, BoxY + 52.0f, Font, 1.0f);
	DrawText(EnvLine,   SubtleColor, BoxX + 14.0f, BoxY + 72.0f, Font, 1.0f);
	DrawText(PerfLine,  SubtleColor, BoxX + 14.0f, BoxY + 92.0f, Font, 1.0f);

	// Brief underwater crest submersion indicator on Rooftop
	if (Sim->bRooftopObserverSubmerged)
	{
		const FString SubMsg = FString::Printf(TEXT("CREST SUBMERSION (%.1f m)"), Sim->RooftopSubmersionDepthMeters);
		const float WarnW = 240.0f;
		const float WarnX = (Canvas->ClipX - WarnW) * 0.5f;
		DrawRect(FLinearColor(0.04f, 0.22f, 0.24f, 0.72f), WarnX, 24.0f, WarnW, 30.0f);
		DrawText(SubMsg, AccentColor, WarnX + 20.0f, 32.0f, Font, 1.05f);
	}

	// Bottom-left minimal unobtrusive corner hint
	FString Legend = TEXT("[Tab] Menu  [1/2/3] View  [T] Wave  [H] HUD");
	if (Sim->ActivePerspective == ETheWavesPerspective::Ship) Legend += TEXT("  [V] Ship camera");
	const float LegY = Canvas->ClipY - 38.0f;
	DrawRect(FLinearColor(0.03f, 0.05f, 0.07f, 0.54f), BoxX, LegY, 420.0f, 24.0f);
	DrawText(Legend, SubtleColor, BoxX + 12.0f, LegY + 5.0f, Font, 0.94f);
}
