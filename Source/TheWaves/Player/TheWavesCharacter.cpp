#include "Player/TheWavesCharacter.h"
#include "Camera/PlayerCameraManager.h"
#include "Camera/CameraComponent.h"
#include "Components/BoxComponent.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "Player/TheWavesPlayerController.h"
#include "Ship/TheWavesTallShipActor.h"
#include "Simulation/TheWavesTsunamiMath.h"
#include "TheWaves.h"

ATheWavesCharacter::ATheWavesCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	GetCapsuleComponent()->InitCapsuleSize(34.0f, 88.0f);

	// Human eye height: capsule half-height (88 cm) + camera Z (78 cm) + ~2 cm floor hover = 168 cm
	FirstPersonCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FirstPersonCamera"));
	FirstPersonCamera->SetupAttachment(GetCapsuleComponent());
	FirstPersonCamera->SetRelativeLocation(FVector(0.0f, 0.0f, 78.0f));
	FirstPersonCamera->bUsePawnControlRotation = true;
	FirstPersonCamera->SetFieldOfView(72.0f);

	bUseControllerRotationPitch = false;
	bUseControllerRotationYaw = true;
	bUseControllerRotationRoll = false;

	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->MaxWalkSpeed = 340.0f;
		MoveComp->MaxAcceleration = 2048.0f;
		MoveComp->GroundFriction = 8.0f;
		MoveComp->BrakingDecelerationWalking = 2048.0f;
		MoveComp->AirControl = 0.25f;
		MoveComp->MaxStepHeight = 45.0f;
		MoveComp->SetWalkableFloorAngle(55.0f);
		// Keep camera/capsule level while standing on pitching/rolling Tall Ship deck
		MoveComp->bIgnoreBaseRotation = true;
		MoveComp->bImpartBaseVelocityX = false;
		MoveComp->bImpartBaseVelocityY = false;
		MoveComp->bImpartBaseVelocityZ = false;
	}
}

void ATheWavesCharacter::BeginPlay()
{
	Super::BeginPlay();

	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		Sim->OnPerspectiveChanged.AddDynamic(this, &ATheWavesCharacter::HandlePerspectiveChanged);
		Sim->OnSimulationReset.AddDynamic(this, &ATheWavesCharacter::HandleSimulationReset);
		MoveToPerspective(Sim->ActivePerspective);
	}
}

void ATheWavesCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);

	PlayerInputComponent->BindAxis(TEXT("MoveForward"), this, &ATheWavesCharacter::MoveForward);
	PlayerInputComponent->BindAxis(TEXT("MoveRight"), this, &ATheWavesCharacter::MoveRight);
	PlayerInputComponent->BindAxis(TEXT("Turn"), this, &ATheWavesCharacter::Turn);
	PlayerInputComponent->BindAxis(TEXT("LookUp"), this, &ATheWavesCharacter::LookUp);
}

bool ATheWavesCharacter::IsMenuOpen() const
{
	if (const ATheWavesPlayerController* WavesPC = Cast<ATheWavesPlayerController>(Controller))
	{
		return WavesPC->IsMenuOpen();
	}
	return false;
}

void ATheWavesCharacter::MoveForward(float Value)
{
	if (IsMenuOpen())
	{
		return;
	}
	if (!FMath::IsNearlyZero(Value) && Controller)
	{
		const FRotator YawRot(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
		const FVector Dir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::X);
		AddMovementInput(Dir, Value);
	}
}

void ATheWavesCharacter::MoveRight(float Value)
{
	if (IsMenuOpen())
	{
		return;
	}
	if (!FMath::IsNearlyZero(Value) && Controller)
	{
		const FRotator YawRot(0.0f, Controller->GetControlRotation().Yaw, 0.0f);
		const FVector Dir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::Y);
		AddMovementInput(Dir, Value);
	}
}

void ATheWavesCharacter::Turn(float Value)
{
	if (IsMenuOpen())
	{
		return;
	}
	if (!FMath::IsNearlyZero(Value))
	{
		AddControllerYawInput(Value * MouseSensitivity);
	}
}

void ATheWavesCharacter::LookUp(float Value)
{
	if (IsMenuOpen())
	{
		return;
	}
	if (!FMath::IsNearlyZero(Value))
	{
		// DefaultInput.ini maps MouseY with Scale=-1.0; UE AddPitchInput multiplies by -2.5.
		// Passing +Value (not -Value) ensures moving mouse UP pitches the camera UP.
		AddControllerPitchInput(Value * MouseSensitivity);
	}
}

ATheWavesTallShipActor* ATheWavesCharacter::FindTallShip()
{
	if (!CachedShipActor.IsValid() && GetWorld())
	{
		CachedShipActor = Cast<ATheWavesTallShipActor>(
			UGameplayStatics::GetActorOfClass(GetWorld(), ATheWavesTallShipActor::StaticClass()));
	}
	return CachedShipActor.Get();
}

void ATheWavesCharacter::MoveToPerspective(ETheWavesPerspective Perspective)
{
	UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim)
	{
		return;
	}

	FVector TargetLoc = Sim->GetPerspectiveSpawnLocationUE(Perspective);
	FRotator TargetRot = Sim->GetPerspectiveSpawnRotationUE(Perspective);

	ATheWavesTallShipActor* Ship = (Perspective == ETheWavesPerspective::Ship) ? FindTallShip() : nullptr;
	if (ATheWavesTallShipActor* TallShip = FindTallShip())
	{
		RemoveTickPrerequisiteActor(TallShip);
		GetCharacterMovement()->RemoveTickPrerequisiteActor(TallShip);
	}
	if (Ship)
	{
		AddTickPrerequisiteActor(Ship);
		GetCharacterMovement()->AddTickPrerequisiteActor(Ship);
		const FTransform ShipSpawn = Ship->GetDeckSpawnTransformUE();
		TargetLoc = ShipSpawn.GetLocation();
		TargetRot = ShipSpawn.GetRotation().Rotator();
	}

	bUseControllerRotationPitch = false;
	bUseControllerRotationRoll = false;
	bUseControllerRotationYaw = true;

	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->StopMovementImmediately();
		MoveComp->SetBase(static_cast<UPrimitiveComponent*>(nullptr));
	}

	// Teleport cleanly with bIsATest=false, bNoCheck=true so minor overlaps cannot reject the move
	TeleportTo(TargetLoc, FRotator(0.0f, TargetRot.Yaw, 0.0f), false, true);

	if (Controller)
	{
		Controller->SetControlRotation(TargetRot);
	}
	SetActorRotation(FRotator(0.0f, TargetRot.Yaw, 0.0f));

	if (UCharacterMovementComponent* MoveComp = GetCharacterMovement())
	{
		MoveComp->StopMovementImmediately();
		MoveComp->SetMovementMode(MOVE_Walking);
		if (GetCapsuleComponent())
		{
			MoveComp->bForceNextFloorCheck = true;
			MoveComp->FindFloor(GetCapsuleComponent()->GetComponentLocation(), MoveComp->CurrentFloor, false);
			if (MoveComp->CurrentFloor.IsWalkableFloor())
			{
				MoveComp->SetBase(MoveComp->CurrentFloor.HitResult.GetComponent());
			}
		}

		const FString FloorActorName = MoveComp->CurrentFloor.HitResult.GetActor()
			? MoveComp->CurrentFloor.HitResult.GetActor()->GetName()
			: TEXT("None");
		UE_LOG(LogTheWaves, Log,
			TEXT("[Observer] MoveToPerspective(%s) Loc=(%.1f, %.1f, %.1f) Mode=%d WalkableFloor=%d FloorDist=%.1f FloorActor=%s"),
			*Sim->GetPerspectiveDisplayName(),
			GetActorLocation().X, GetActorLocation().Y, GetActorLocation().Z,
			static_cast<int32>(MoveComp->MovementMode),
			MoveComp->CurrentFloor.IsWalkableFloor() ? 1 : 0,
			MoveComp->CurrentFloor.FloorDist,
			*FloorActorName);
	}
}

void ATheWavesCharacter::HandlePerspectiveChanged(ETheWavesPerspective NewPerspective)
{
	MoveToPerspective(NewPerspective);
}

void ATheWavesCharacter::HandleSimulationReset()
{
	if (UTheWavesSimulationSubsystem* Sim = GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>())
	{
		if (Sim->ActivePerspective == ETheWavesPerspective::Ship)
		{
			MoveToPerspective(ETheWavesPerspective::Ship);
		}
	}
}

bool ATheWavesCharacter::IsProtectedInDryApartment() const
{
	const UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim || Sim->ActivePerspective != ETheWavesPerspective::Apartment)
	{
		return false;
	}
	return FTheWavesTsunamiMath::IsInsideDryApartmentUE(GetEyeWorldLocationUE());
}

FVector ATheWavesCharacter::GetEyeWorldLocationUE() const
{
	return FirstPersonCamera ? FirstPersonCamera->GetComponentLocation() : (GetActorLocation() + FVector(0.0f, 0.0f, 78.0f));
}

bool ATheWavesCharacter::VerifyMovementCheck(FString& OutReport)
{
	UWorld* World = GetWorld();
	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	UCapsuleComponent* Capsule = GetCapsuleComponent();
	if (!World || !MoveComp || !Capsule)
	{
		OutReport = TEXT("FAIL: Missing World/MoveComp/Capsule");
		return false;
	}

	const FVector Loc = GetActorLocation();
	const FVector EyeLoc = GetEyeWorldLocationUE();
	MoveComp->FindFloor(Loc, MoveComp->CurrentFloor, false);

	const bool bIsWalking = (MoveComp->MovementMode == MOVE_Walking || MoveComp->MovementMode == MOVE_NavWalking);
	const bool bWalkableFloor = MoveComp->CurrentFloor.IsWalkableFloor();
	const double FloorZ = bWalkableFloor ? MoveComp->CurrentFloor.HitResult.ImpactPoint.Z : (Loc.Z - Capsule->GetScaledCapsuleHalfHeight());
	const double EyeHeightAboveFloor = EyeLoc.Z - FloorZ;

	// Sweep capsule 40 cm forward and right to confirm movement is unobstructed
	FCollisionQueryParams QueryParams(SCENE_QUERY_STAT(VerifyMovementCheck), false, this);
	const FCollisionShape CapsuleShape = FCollisionShape::MakeCapsule(
		Capsule->GetScaledCapsuleRadius() * 0.92f,
		Capsule->GetScaledCapsuleHalfHeight() * 0.90f);
	const FRotator YawRot(0.0f, Controller ? Controller->GetControlRotation().Yaw : GetActorRotation().Yaw, 0.0f);
	const FVector FwdDir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::X);
	const FVector RightDir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::Y);

	FHitResult FwdHit, RightHit;
	const bool bFwdBlocked = World->SweepSingleByChannel(FwdHit, Loc, Loc + FwdDir * 40.0f, FQuat::Identity, ECC_Pawn, CapsuleShape, QueryParams);
	const bool bRightBlocked = World->SweepSingleByChannel(RightHit, Loc, Loc + RightDir * 40.0f, FQuat::Identity, ECC_Pawn, CapsuleShape, QueryParams);

	TArray<AActor*> OverlappingActors;
	GetOverlappingActors(OverlappingActors);

	const FString FloorActorName = MoveComp->CurrentFloor.HitResult.GetActor()
		? MoveComp->CurrentFloor.HitResult.GetActor()->GetName()
		: TEXT("None");
	const UObject* BaseObj = MoveComp->GetMovementBaseObject();
	const FString BaseName = BaseObj ? BaseObj->GetName() : TEXT("None");

	const bool bOk = bIsWalking && bWalkableFloor && (!bFwdBlocked || !bRightBlocked);
	OutReport = FString::Printf(
		TEXT("%s | Loc=(%.1f,%.1f,%.1f) EyeAboveFloor=%.1fcm Mode=%d Walkable=%d Floor=%s Base=%s FwdClear=%d RightClear=%d Overlaps=%d"),
		bOk ? TEXT("PASS") : TEXT("FAIL"),
		Loc.X, Loc.Y, Loc.Z,
		EyeHeightAboveFloor,
		static_cast<int32>(MoveComp->MovementMode),
		bWalkableFloor ? 1 : 0,
		*FloorActorName,
		*BaseName,
		bFwdBlocked ? 0 : 1,
		bRightBlocked ? 0 : 1,
		OverlappingActors.Num());

	UE_LOG(LogTheWaves, Log, TEXT("[VerifyMovementCheck] %s"), *OutReport);
	return bOk;
}

void ATheWavesCharacter::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	UTheWavesSimulationSubsystem* Sim = GetWorld() ? GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>() : nullptr;
	if (!Sim)
	{
		return;
	}

	if (Sim->ActivePerspective == ETheWavesPerspective::Rooftop)
	{
		// The parapets provide normal collision. Recover only if the capsule
		// has actually escaped the deck, rather than pinning it vertically.
		const FVector Position = GetActorLocation();
		const double X = FTheWavesTsunamiMath::RooftopSiteX * 100.0;
		const double Y = FTheWavesTsunamiMath::RooftopSiteZ * 100.0;
		if (FMath::Abs(Position.X - X) > 820.0 || FMath::Abs(Position.Y - Y) > 1000.0
			|| Position.Z < (FTheWavesTsunamiMath::RooftopDeckY - 0.5) * 100.0)
		{
			MoveToPerspective(ETheWavesPerspective::Rooftop);
		}
	}
	else if (Sim->ActivePerspective == ETheWavesPerspective::Ship)
	{
		if (ATheWavesTallShipActor* Vessel = FindTallShip())
		{
			auto* Movement = GetCharacterMovement();
			if (!Movement->GetMovementBaseObject())
			{
				// During fast heave a floor query can lose the deck for a tick.
				// Apply carry only while unbased; CharacterMovement owns it otherwise.
				const FVector Carry = Vessel->ComputeCarriedWorldDelta(GetActorLocation());
				AddActorWorldOffset(Carry, false, nullptr, ETeleportType::None);
				// A fast crest can move the floor past an unbased capsule between physics ticks.
				// Recover feet on the deck at the same local walking position once outside walkable height.
				const FTransform Deck = Vessel->GetActorTransform();
				FVector DeckPosition = Deck.InverseTransformPosition(GetActorLocation());
				if (DeckPosition.Z < 45.0 && FMath::Abs(DeckPosition.X) < 390.0
					&& FMath::Abs(DeckPosition.Y) < 1600.0)
				{
					DeckPosition.Z = GetCapsuleComponent()->GetScaledCapsuleHalfHeight() + 4.0;
					SetActorLocation(Deck.TransformPosition(DeckPosition), false, nullptr, ETeleportType::TeleportPhysics);
					Movement->Velocity.Z = 0.0;
					Movement->SetMovementMode(MOVE_Walking);
					Movement->bForceNextFloorCheck = true;
				}
			}
		}
	}

	const auto* PC = Cast<APlayerController>(Controller);
	const bool External = PC && PC->GetViewTarget()!=this && PC->PlayerCameraManager;
	Sim->UpdateObserverState(External ? PC->PlayerCameraManager->GetCameraLocation() : GetEyeWorldLocationUE());
}
