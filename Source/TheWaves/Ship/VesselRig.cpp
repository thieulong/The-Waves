#include "Ship/TheWavesTallShipActor.h"
#include "Camera/CameraTypes.h"
#include "Materials/MaterialInterface.h"
#include "ProceduralMeshComponent.h"

namespace
{
struct FRigSection
{
	TArray<FVector> P, N;
	TArray<int32> I;
	TArray<FVector2D> UV;

	void Quad(int32 A,int32 B,int32 C,int32 D)
	{
		I.Append({A,C,B,B,C,D});
	}

	// Ship-local metres, converted once on upload. All stays share one draw section.
	void Line(const FVector& A,const FVector& B,double Radius)
	{
		const FVector Axis=(B-A).GetSafeNormal();
		FVector X,Y;
		Axis.FindBestAxisVectors(X,Y);
		const int32 Start=P.Num();
		for (int32 J=0; J<=6; ++J)
		{
			const double Angle=J*UE_TWO_PI/6.;
			const FVector R=X*FMath::Cos(Angle)+Y*FMath::Sin(Angle);
			P.Add((A+R*Radius)*100.); P.Add((B+R*Radius)*100.);
			N.Add(R); N.Add(R);
			UV.Add(FVector2D(J/6.,0)); UV.Add(FVector2D(J/6.,(B-A).Size()));
			const int32 K=Start+J*2;
			if (J) Quad(K-2,K-1,K,K+1);
		}
	}

	void Upload(UProceduralMeshComponent* Mesh,int32 Index,UMaterialInterface* Mat)
	{
		Mesh->CreateMeshSection(Index,P,I,N,UV,TArray<FColor>(),TArray<FProcMeshTangent>(),false);
		Mesh->SetMaterial(Index,Mat);
	}
};
}

void ATheWavesTallShipActor::BuildUpperRig()
{
	UMaterialInterface* Cloth=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Maritime/M_Topsail.M_Topsail"));
	UMaterialInterface* Oak=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Materials/MI_OakShipPlanks.MI_OakShipPlanks"));
	if (!Cloth || !Oak)
	{
		UE_LOG(LogTemp,Warning,TEXT("UpperRig material missing"));
		return;
	}
	auto* Rig=NewObject<UProceduralMeshComponent>(this,TEXT("UpperRig"));
	Rig->SetupAttachment(ShipRoot);
	Rig->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Rig->SetCanEverAffectNavigation(false);
	Rig->RegisterComponent();
	FRigSection Canvas, Lines;
	auto Sail=[&](double Y,double Top,double Drop,double HalfWidth)
	{
		// Square topsails are wider at the clews, scalloped at the foot and
		// bowed forward. The cloth material adds smaller wind-driven motion.
		Lines.Line({-HalfWidth-.42,Y,Top},{HalfWidth+.42,Y,Top},.085);
		const int32 Start=Canvas.P.Num();
		constexpr int32 Cols=36,Rows=14;
		auto At=[=](double U,double V)
		{
			const double Side=2.*U-1.;
			const double Bow=FMath::Sin(UE_PI*V*.89);
			const double Fold=.065*FMath::Sin(20.*UE_PI*U+.8*V);
			return FVector(Side*HalfWidth*(.94+.13*V),
				Y-Bow*(1.55-.71*Side*Side+Fold)-.32*V,
				Top-Drop*V+.72*V*V*(1.-Side*Side));
		};
		for (int32 J=0; J<=Rows; ++J)
		for (int32 K=0; K<=Cols; ++K)
		{
			const double U=double(K)/Cols,V=double(J)/Rows;
			const FVector P=At(U,V);
			Canvas.P.Add(P*100.);
			Canvas.N.Add(((At(U+.001,V)-P)^(At(U,V+.001)-P)).GetSafeNormal());
			Canvas.UV.Add(FVector2D(U,V));
			const int32 D=Start+J*(Cols+1)+K;
			if (J && K) Canvas.Quad(D-Cols-2,D-Cols-1,D-1,D);
		}
		for (int32 S : {-1,1})
		{
			Lines.Line({S*(HalfWidth+.4),Y,Top},{0,Y+.2,Top+2.3},.031);
			Lines.Line(At(S>0?1.:0.,1.),{S*4.5,Y+1.,1.},.034);
		}
	};
	Sail(-12.9,14.55,6.12,5.15);
	Sail(-12.8,21.25,5.0,4.24);
	Sail(2.05,23.48,4.91,4.86);
	Sail(2.12,30.6,5.0,3.74);
	for (const double Y : {-12.3,2.45,15.1})
	{
		const double H=Y>10.?14.1:(Y<0.?14.6:18.35);
		for (int32 S : {-1,1})
		{
			const FVector Head(S*.48,Y,H);
			const FVector Foot(S*(Y<0.?4.73:5.25),Y,.22);
			// Anchor the shrouds to chain plates down the side of the hull.
			for (int32 J=-2; J<=2; ++J)
			{
				const FVector A=Foot+FVector(0,J*.65,0);
				Lines.Line(A,A+FVector(-S*.44,0,-2.15),.065);
			}
			for (int32 J=-2;J<=2;++J)
				Lines.Line(Foot+FVector(0,J*.65,0),Head+FVector(0,J*.11,0),.042);
			for (double Z=1.4;Z<H-.25;Z+=.44)
			{
				const double F=(Z-1.)/(H-1.);
				const FVector P=FMath::Lerp(Foot,Head,F);
				const FVector Offset(0,FMath::Lerp(1.31,.23,F),0);
				Lines.Line(P-Offset,P+Offset,.022);
			}
		}
	}
	// Cap rails join the higher forecastle and quarterdeck across the waist.
	for (const double Side : {-1.,1.})
	{
		const double X = Side*4.18;
		for (int32 J=0; J<=12; ++J)
		{
			const double Y = -6.4+J*1.20;
			Lines.Line({X,Y,-.45},{X,Y,1.02},.078);
		}
		Lines.Line({X,-6.4,1.02},{X,8.,1.02},.09);
		Lines.Line({X,-6.4,.48},{X,8.,.48},.048);
		Lines.Line({X,-6.4,.04},{X,8.,.04},.135);
	}
	Lines.Line({0,-26.,2.4},{0,-12.3,23.5},.047);
	Lines.Line({0,-12.3,23.5},{0,2.45,32.9},.045);
	Lines.Line({0,2.45,32.9},{0,15.1,23.},.045);
	if (Cloth) Canvas.Upload(Rig,0,Cloth);
	Rig->SetMeshSectionVisible(0,false);
	Lines.Upload(Rig,1,Oak);
	UE_LOG(LogTemp,Display,TEXT("UpperRig canvas=%d standingRigging=%d triangles"),Canvas.I.Num()/3,Lines.I.Num()/3);
}

void ATheWavesTallShipActor::CalcCamera(float DeltaTime,FMinimalViewInfo& View)
{
	// Stable horizon on the unobstructed river side. Track heave without
	// amplifying the ship's roll through a long camera arm.
	const FRotator Bearing(0,GetActorRotation().Yaw,0);
	View.Location=GetActorLocation()+Bearing.RotateVector(FVector(-4740,3300,1120));
	View.Rotation=(GetActorLocation()+FVector(0,0,1240)-View.Location).Rotation();
	View.FOV=71.f;
}
