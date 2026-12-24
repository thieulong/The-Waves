#include "Player/TheWavesGameMode.h"
#include "Player/TheWavesCharacter.h"
#include "Player/TheWavesPlayerController.h"
#include "UI/TheWavesHUD.h"

ATheWavesGameMode::ATheWavesGameMode()
{
	DefaultPawnClass = ATheWavesCharacter::StaticClass();
	PlayerControllerClass = ATheWavesPlayerController::StaticClass();
	HUDClass = ATheWavesHUD::StaticClass();
}
