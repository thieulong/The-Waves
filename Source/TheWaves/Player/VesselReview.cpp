#include "Player/TheWavesPlayerController.h"
#if !UE_BUILD_SHIPPING
#include "Camera/CameraActor.h"
#include "EngineUtils.h"
#include "Player/TheWavesCharacter.h"
#include "Ship/TheWavesTallShipActor.h"
#include "Simulation/TheWavesSimulationSubsystem.h"
#include "Water/TheWavesOceanActor.h"
#include "ProceduralMeshComponent.h"
#include "UnrealClient.h"

namespace
{
double TopSurface(UProceduralMeshComponent* Mesh, const FVector& Point)
{
	const auto* Section = Mesh->GetProcMeshSection(0);
	if (!Section) return -1.e6;
	const FVector P = Mesh->GetComponentTransform().InverseTransformPosition(Point);
	const auto& I = Section->ProcIndexBuffer;
	const auto& V = Section->ProcVertexBuffer;
	double H = -1.e6;
	for (int32 K=0; K+2<I.Num(); K+=3)
	{
		const FVector A=V[I[K]].Position, B=V[I[K+1]].Position, C=V[I[K+2]].Position;
		if (P.X < FMath::Min3(A.X,B.X,C.X) || P.X > FMath::Max3(A.X,B.X,C.X) ||
			P.Y < FMath::Min3(A.Y,B.Y,C.Y) || P.Y > FMath::Max3(A.Y,B.Y,C.Y)) continue;
		const FVector2D AB(B-A), AC(C-A), AP(P-A);
		const double Det = AB ^ AC;
		if (FMath::Abs(Det)<1.e-6) continue;
		const double U=(AP^AC)/Det, W=(AB^AP)/Det;
		if (U>=-1.e-6 && W>=-1.e-6 && U+W<=1.000001)
			H=FMath::Max(H,A.Z+(B.Z-A.Z)*U+(C.Z-A.Z)*W);
	}
	return Mesh->GetComponentTransform().TransformPosition(FVector(P.X,P.Y,H)).Z;
}
}

void ATheWavesPlayerController::TickVesselReview()
{
	auto* Sim=GetWorld()->GetSubsystem<UTheWavesSimulationSubsystem>();
	auto* Player=Cast<ATheWavesCharacter>(GetPawn());
	TActorIterator<ATheWavesTallShipActor> Ship(GetWorld());
	TActorIterator<ATheWavesOceanActor> Sea(GetWorld());
	if (!Sim || !Player || !Ship || !Sea) return;
	const int32 Frame=ReviewCase++;
	if (Frame==0)
	{
		Sim->SetPerspective(ETheWavesPerspective::Ship);
		Sim->SetWeatherMode(ETheWavesWeatherMode::Clear);
		Sim->SetTimeOfDayHours(15.f);
		Sim->TriggerTsunami();
		Sim->SetPaused(true);
		Sim->SimTime=2.;
	}
	const auto Xf=Ship->GetActorTransform();
	if (Frame==8)
	{
		const auto Pos=Xf.TransformPosition(FVector(5100,-3850,1650));
		const auto Target=Xf.TransformPosition(FVector(0,0,1050));
		auto* Cam=GetWorld()->SpawnActor<ACameraActor>(Pos,(Target-Pos).Rotation());
		SetViewTarget(Cam);
	}
	if (Frame==20 || Frame==32)
	{
		ToggleVesselCamera();
		bReviewFailed |= Frame==20 ? GetViewTarget()!=*Ship : GetViewTarget()!=Player;
		UE_LOG(LogTemp,Display,TEXT("VesselCamera %s"),bReviewFailed?TEXT("FAIL"):TEXT("PASS"));
	}
	if (Frame==44) SetControlRotation(FRotator(0,Ship->GetActorRotation().Yaw+86,0));
	if (Frame==55) SetControlRotation(Ship->GetDeckSpawnTransformUE().Rotator());
	if (Frame>=56 && Frame<=156) Sim->SimTime=55.+(Frame-56)*0.1;
	if (Frame==159) Sim->SimTime=118.;
	if (Frame==171) Sim->SimTime=245.;
	if (Frame>=57 && Frame<=157)
	{
		const auto Eye=Player->GetEyeWorldLocationUE();
		const double Surface=TopSurface(Sea->OceanMesh,Eye);
		const double Mid=TopSurface(Sea->OceanMesh,Xf.GetLocation());
		UE_LOG(LogTemp,Display,TEXT("VesselDepth t=%.1f deck=%.2f mid=%.2f eye=%.2f water=%.2f clearance=%.2f"),55.+(Frame-57)*.1,Xf.GetLocation().Z*.01,Mid*.01,Eye.Z*.01,Surface*.01,(Eye.Z-Surface)*.01);
	}
	if (Frame==17 || Frame==29 || Frame==41 || Frame==52 || Frame==76 || Frame==86 || Frame==90 || Frame==96 || Frame==106 || Frame==116 || Frame==156 || Frame==168 || Frame==181)
	{
		const FString File=FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir()/FString::Printf(TEXT("Vessel_%03d.png"),Frame));
		UE_LOG(LogTemp,Display,TEXT("VesselImage %s"),*File);
		FScreenshotRequest::RequestScreenshot(File,false,false);
	}
	if (Frame==185)
	{
		Sim->SetPerspective(ETheWavesPerspective::Rooftop);
		Sim->SimTime=79.;
	}
	if (Frame>=186 && Frame<=286)
	{
		const FVector Eye=Player->GetEyeWorldLocationUE();
		const double Water=TopSurface(Sea->OceanMesh,Eye)*.01;
		UE_LOG(LogTemp,Display,TEXT("RoofDepth t=%.1f eye=%.2f water=%.2f clearance=%.2f"),Sim->SimTime,Eye.Z*.01,Water,Eye.Z*.01-Water);
		if (Frame==198 || Frame==235 || Frame==277)
		{
			const FString File=FPaths::ConvertRelativePathToFull(FPaths::ProjectSavedDir()/FString::Printf(TEXT("Roof_%03d.png"),Frame));
			UE_LOG(LogTemp,Display,TEXT("VesselImage %s"),*File);
			FScreenshotRequest::RequestScreenshot(File,false,false);
		}
		Sim->SimTime+=.1;
	}
	if (Frame==290)
    {
        Sim->TsunamiParams.CrestHeight=100.;
        Sim->TsunamiParams.SurgeHeight=84.825;
        Sim->SimTime=84.;
    }
    if(Frame==298 || Frame==310)
    {
        auto Eye=Player->GetEyeWorldLocationUE();
        double Level=TopSurface(Sea->OceanMesh,Eye)*.01;
        UE_LOG(LogTemp,Display,TEXT("ExtremeReview %d water=%.2f eye=%.2f"),Frame,Level,Eye.Z*.01);
    }
    if(Frame==300) Sim->SetPerspective(ETheWavesPerspective::Apartment);
    if(Frame>=314) FPlatformMisc::RequestExit(false);
}
#endif
