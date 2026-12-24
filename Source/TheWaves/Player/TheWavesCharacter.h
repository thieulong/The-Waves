#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "Simulation/TheWavesSimulationSubsystem.h"
#include "TheWavesCharacter.generated.h"

class UCameraComponent;
class ATheWavesTallShipActor;

/**
 * First-person observer character supporting WASD movement, mouse look,
 * dry-room protection in the Apartment, rooftop submersion tracking,
 * and smooth single-application platform carry on the Tall Ship deck.
 */
UCLASS()
class THEWAVES_API ATheWavesCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	ATheWavesCharacter();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaTime) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Camera")
	TObjectPtr<UCameraComponent> FirstPersonCamera;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Movement")
	float MouseSensitivity = 1.0f;

	UFUNCTION(BlueprintCallable, Category = "Observer")
	void MoveToPerspective(ETheWavesPerspective Perspective);

	UFUNCTION(BlueprintCallable, Category = "Observer")
	bool IsProtectedInDryApartment() const;

	UFUNCTION(BlueprintCallable, Category = "Observer")
	FVector GetEyeWorldLocationUE() const;

	/** Runs a diagnostic walkability & capsule-clearance check for QA verification. */
	UFUNCTION(BlueprintCallable, Category = "Observer|QA")
	bool VerifyMovementCheck(FString& OutReport);

protected:
	void MoveForward(float Value);
	void MoveRight(float Value);
	void Turn(float Value);
	void LookUp(float Value);

	UFUNCTION()
	void HandlePerspectiveChanged(ETheWavesPerspective NewPerspective);

	UFUNCTION()
	void HandleSimulationReset();

private:
	TWeakObjectPtr<ATheWavesTallShipActor> CachedShipActor;
	ATheWavesTallShipActor* FindTallShip();

	bool IsMenuOpen() const;
};
