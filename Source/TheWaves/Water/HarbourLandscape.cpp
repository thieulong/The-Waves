#include "ProceduralMeshComponent.h"
#include "Traffic/DistrictRoad.h"
#include "Water/UrbanBreaker.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "Simulation/TheWavesTsunamiMath.h"

namespace
{
// Metres, same horizontal axes as RiverSection. Batch by district, never tick.
struct FHarbourBatch
{
    TArray<FVector> V,N;
    TArray<int32> I;
    TArray<FColor> C;
    FRandomStream Seed{79261};
    float R(float A,float B) { return Seed.FRandRange(A,B); }

    void Face(FVector A,FVector B,FVector D,FVector E,FColor Tint)
    {
        int32 K=V.Num();
        FVector Normal=FVector::CrossProduct(B-A,E-A).GetSafeNormal();
        for (auto P : {A,B,D,E})
        {
            V.Add(P*100.);
            N.Add(Normal);
            C.Add(Tint);
        }
        I.Append({K,K+2,K+1,K,K+3,K+2});
    }
    void Block(FVector P,double X,double Y,double H,FColor Tint)
    {
        FVector U(X*.5,0,0), W(0,Y*.5,0), Z(0,0,H);
        FVector A=P-U-W,B=P+U-W,D=P+U+W,E=P-U+W;
        Face(A,B,B+Z,A+Z,Tint);
        Face(B,D,D+Z,B+Z,Tint);
        Face(D,E,E+Z,D+Z,Tint);
        Face(E,A,A+Z,E+Z,Tint);
        Face(A+Z,B+Z,D+Z,E+Z,Tint);
    }
    void Cluster(FVector P, double Radius,double H,FColor Tint)
    {
        FVector Base[8],Top[8];
        double Start=R(0,2);
        for(int J=0;J<8;++J)
        {
            double A=Start+J*PI*.25;
            FVector Dir(FMath::Cos(A),FMath::Sin(A),0);
            Base[J]=P+Dir*Radius*R(.72,1.18)-FVector(0,0,H*.34);
            Top[J]=P+Dir*Radius*R(.41,.82)+FVector(0,0,H*R(.33,.68));
        }
        for(int J=0;J<8;++J)
        {
            int K=(J+1)%8;
            Face(Base[J],Base[K],Top[K],Top[J],Tint);
            Face(Top[J],Top[K],P+FVector(0,0,H*.77),P+FVector(0,0,H*.77),Tint);
        }
    }
    void Flush(AActor* Owner,UMaterialInterface* Mat,bool bDistrict=false)
    {
        auto* Mesh=NewObject<UProceduralMeshComponent>(Owner);
        Mesh->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Mesh->SetCanEverAffectNavigation(false);
        Mesh->SetCastShadow(bDistrict);
        Mesh->CreateMeshSection(0,V,I,N,TArray<FVector2D>(),C,TArray<FProcMeshTangent>(),false);
        Mesh->SetMaterial(0,Mat);
        Mesh->RegisterComponent();
        Owner->AddInstanceComponent(Mesh);
        V.Reset(); I.Reset(); N.Reset(); C.Reset();
    }
};
}

void BuildHarbour(AActor* Owner,FUrbanBreaker& Breaker)
{
    auto* Mat=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Maritime/M_Estuary.M_Estuary"));
    if (!ensure(Mat)) return;
    FHarbourBatch M;
    const FColor Grass(15,26,9),Stone(59,55,48),Path(88,82,71),Metal(12,15,16);
    for(int Side : {-1,1})
    {
        FVector Prev[7];
        for(int J=0;J<=265;++J)
        {
            double Y=-910.+529.*J/265.;
            auto Section=FTheWavesTsunamiMath::RiverSection(Y);
            double X=Section.X+Side*Section.Y;
            auto Bank=[=](double D,double Z){return FVector(X+Side*D,Y,Z);};
            double Edge=M.R(-.48,.48);
            FVector Row[]={Bank(-4,-4),Bank(Edge,.16),Bank(2+Edge,1.21),
                Bank(4,1.76),Bank(7,1.76),Bank(12,1.75),FVector(Side<0?-630.:-229.,Y,1.73)};
            FColor Surface[]={Stone,FColor(122,93,58),FColor(158,127,86),Path,FColor(97,78,49),Grass};
            for(int K=0;K<6 && J>0;++K)
            {
                if(Side>0) M.Face(Prev[K],Prev[K+1],Row[K+1],Row[K],Surface[K]);
                else M.Face(Prev[K+1],Prev[K],Row[K],Row[K+1],Surface[K]);
            }
            for(int K=0;K<7;++K) Prev[K]=Row[K];
            for(int K=0;K<3;++K)
            {
                float D=M.R(-.55,1.85), L=M.R(.35,.99);
                int G=M.Seed.RandRange(19,66);
                M.Cluster(Bank(D,.19+.51*D)+FVector(0,M.R(-1,1),0),L,L,FColor(G,G-2,G-5));
            }
            if(FMath::Abs(Y+714)<10 || FMath::Abs(Y+438)<10) continue;
            if(J%12==0)
            {
                M.Block(Bank(7.18,1.7),.13,.13,4.2,Metal);
                M.Block(Bank(6.78,5.84),1,.24,.12,Metal);
                M.Block(Bank(6.46,5.78),.39,.21,.06,Path);
            }
            if(M.R(0,1)<.68)
            {
                int G=M.Seed.RandRange(22,53);
                M.Cluster(Bank(M.R(8,14),2.1),M.R(1,3),M.R(1,3),FColor(G/2,G,G/4));
            }
        }
        M.Flush(Owner,Mat);
    }
    // Close the estuary at the inland end. Continue the western shore into
    // wooded headlands so open ocean remains visible only beyond the coast.
    M.Block(FVector(-544,-23,-3),171,717,4.72,Grass);
    M.Block(FVector(-337,-382,-3),54,2.1,4.73,Stone);
    for(int J=0;J<65;++J)
    {
        auto Ridge=[](int K,int Depth)
        {
            double H=Depth==0?1.72:Depth*(13.+4.*FMath::Sin(.19*K+.24*Depth)+3.*FMath::Cos(.31*K)+.65*FMath::Sin(.65*K));
            return FVector(-629.-Depth*172.,-910.+K*24.,H);
        };
        for(int D=0;D<6;++D)
            M.Face(Ridge(J,D),Ridge(J+1,D),Ridge(J+1,D+1),Ridge(J,D+1),
                FColor(16+D,28+D,17+4*D));
    }
    // Reuse the cooked tree LOD chain. Keep access clear across both bridges.
    auto* Tree=LoadObject<UStaticMesh>(nullptr,TEXT("/Game/Assets/CC0/vegetation/island_tree_02/island_tree_02_1k/StaticMeshes/island_tree_02.island_tree_02"));
    if(Tree)
    {
        auto* Grove=NewObject<UInstancedStaticMeshComponent>(Owner);
        Grove->SetStaticMesh(Tree);
        Grove->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Grove->SetCanEverAffectNavigation(false);
        Grove->SetCastShadow(false);
        Grove->RegisterComponent();
        Owner->AddInstanceComponent(Grove);
        const auto Bounds=Tree->GetBoundingBox();
        FRandomStream Trees(761);
        for(int J=0;J<76;++J)
        {
            double Y=Trees.FRandRange(-891,-389);
            if(FMath::Abs(Y+714)<14 || FMath::Abs(Y+438)<14) continue;
            auto Cross=FTheWavesTsunamiMath::RiverSection(Y);
            double X=J%4 ? Trees.FRandRange(-447,Cross.X-Cross.Y-19) :
                Trees.FRandRange(Cross.X+Cross.Y+15,-228);
            double Scale=Trees.FRandRange(710,1620)/FMath::Max(1.,Bounds.GetSize().Z);
            Grove->AddInstance(FTransform(FRotator(0,Trees.FRandRange(0,360),0),
                FVector(X*100,Y*100,164-Bounds.Min.Z*Scale),FVector(Scale)));
        }
    }
    // Low-rise terraces with inset glazing bands, cornices and rooftop plant.
    auto Terrace=[&](double X,double Y,int Floors)
    {
        const double W=M.R(11,19),Depth=M.R(10,16);
        int Tone=M.Seed.RandRange(58,136);
        FColor Brick(Tone,Tone*8/10,Tone*6/10,Tone%3?128:64);
        const int Variant=FMath::Abs(FMath::RoundToInt(X*5.+Y*7.))%5;
        double Height=3.2*Floors;
        Breaker.Add(X,Y,W,Depth,Height+1.7);
        M.Block(FVector(X,Y,1.7),W,Depth,Height,Brick);
        M.Block(FVector(X,Y,1.7+Height),W+.5,Depth+.5,.35,Stone);
        M.Block(FVector(X+2,Y-2,2.+Height),4,3,1.6,Path);
        // Recess the top floor of taller terraces and break up the ribbon glazing.
        if(Floors<4 && Variant<3)
        {
            // Pitched clay and slate roofs with overhanging eaves and ridge.
            const FColor Cover=Variant==1?FColor(29,37,45):FColor(79,38,25);
            const double E=2.05+Height, Rise=Depth*.185, L=W*.5+.36;
            for(int S:{-1,1})
            {
                FVector A(X-S*L,Y+S*(Depth*.5+.42),E), B(X+S*L,A.Y,E);
                FVector C(X+S*L,Y,E+Rise), D(X-S*L,Y,E+Rise);
                M.Face(B,A,D,C,Cover);
                FVector End(X+S*W*.5,Y,E);
                M.Face(End-FVector(0,S*Depth*.5,0),End+FVector(0,S*Depth*.5,0),
                       End+FVector(0,.01*S,Rise),End+FVector(0,-.01*S,Rise),Brick);
            }
            M.Block({X,Y,E+Rise-.04},2.*L,.23,.14,Cover);
            M.Block({X-W*.29,Y+Depth*.23,E},.62,.83,Rise+.56,Stone);
            Breaker.Lots.Last().Roof+=Rise;
        }
        else if(Floors>=4)
        {
            Breaker.Lots.Last().Roof+=2.35;
            M.Block(FVector(X-1,Y,Height+2.05),W*.68,Depth*.72,2.35,FColor(13,30,41,8));
            M.Block(FVector(X-1,Y,Height+4.4),W*.71,Depth*.75,.27,Path);
        }
        for(int S:{-1,1})
            for(double F:{-.29,-.09,.12,.31})
            {
                M.Block(FVector(X+F*W,Y+S*Depth*.5,1.74),.32,.36,Height,Brick);
                M.Block(FVector(X+S*W*.5,Y+F*Depth,1.74),.36,.32,Height,Brick);
            }
        for(int Floor=0;Floor<Floors;++Floor)
        {
            double Z=2.64+Floor*3.2;
            for(int S:{-1,1})
            {
                FVector P(X,Y+S*(Depth*.5+.025),Z),U(W*.43,0,0),V(0,0,1.5);
                FVector Q(X+S*(W*.5+.025),Y,Z),T(0,Depth*.39,0);
                FColor Glass(10,19,24,8);
                if(Variant>=3 && Floor>0 && Y>-360.)
                {
                    double Centre=X+S*.16*W, Outer=Y+S*(Depth*.5+.72);
                    M.Block({Centre,Outer,Z-.91},W*.46,1.56,.18,Path);
                    M.Block({Centre,Outer+S*.68,Z-.73},W*.46,.12,.86,FColor(23,40,44,8));
                    M.Block({Centre,Outer+S*.68,Z+.13},W*.46,.15,.085,Metal);
                }
                M.Face(P+S*U,P-S*U,P-S*U+V,P+S*U+V,Glass);
                M.Face(Q-S*T,Q+S*T,Q+S*T+V,Q-S*T+V,Glass);
            }
        }
    };
    for(int J=0;J<19;++J)
    {
        double Y=-875+J*30;
        for(int K=0;K<5;++K)
        {
            double X=-606+K*31;
            if(FMath::Abs(Y+714)<18 || FMath::Abs(Y+438)<18 || M.R(0,1)<.25) continue;
            Terrace(X,Y,M.Seed.RandRange(2,6));
        }
    }
    for(int K=0;K<5;++K)
        M.Block(FVector(-590+31*K,-616,1.76),7,530,.055,Metal);
    for(int J=0;J<7;++J)
        M.Block(FVector(-533,-860+J*90,1.76),165,7,.06,Metal);
    M.Flush(Owner,Mat);
    for(int J=0;J<9;++J)
    {
        double Y=-626+J*28;
        if(FMath::Abs(Y+515)<18 || FMath::Abs(Y+438)<18) continue;
        for(int K=0;K<21;++K)
        {
            double X=-203+K*28;
            if(FMath::Abs(X+113)<19 || FMath::Abs(X+54)<19 || FMath::Abs(X-79)<19 || FMath::Abs(X-159)<19) continue;
            if(M.R(0,1)<.64) Terrace(X,Y,M.Seed.RandRange(2,5));
            else M.Cluster(FVector(X,Y,4),M.R(4,9),6,FColor(14,31,8));
        }
    }
    M.Flush(Owner,Mat);
    // Follow each road in metres, orienting lots along the local tangent.
    // The highway stays on its simulation centreline. Side roads bend around it.
    const FColor Tar(13,14,15,200),Kerb(91,87,79),Paint(171,166,135),Glass(9,21,29,8);
    const FColor Walls[]={{137,118,92},{82,48,32},{112,118,114},{64,65,60},{157,151,130},{113,72,50}};
    const FColor Tile[]={{55,22,13},{21,27,31},{38,41,38},{74,36,22}};
    const FColor Canvas[]={{12,46,43},{89,26,15},{146,95,23},{23,41,69}};
    // Coastal office precinct. The centres match the tower array
    // (54 by 46 metres). Leave the river west of the podiums clear.
    M.Block({75,-737,1.71},594,184,.13,FColor(51,51,47));
    for(int Row=0;Row<=4;++Row)
    {
        const double Y=-829.+Row*46.;
        M.Block({75,Y,1.84},602,9,.065,Tar);
        for(int K=0;K<66;++K)
            if(K%6!=0) M.Block({-222.+K*9.,Y,1.906},3.5,.13,.016,Paint);
        if(Row==4) continue;
        for(int Col=0;Col<11;++Col)
        {
            const double X=-195.+54.*Col;
            M.Block({X,Y+23.,1.84},42,36,.15,Kerb);
            for(int S:{-1,1})
            {
                M.Block({X+S*17.,Y+23.,1.99},4.,22,.28,Stone);
                M.Block({X+S*17.,Y+23.,2.27},3.65,21.62,.23,Grass);
                for(int EndIndex:{-1,1})
                {
                    FVector Root(X+S*17.,Y+23.+EndIndex*7.,2.5);
                    M.Block(Root,.35,.35,3.2,Metal);
                    M.Cluster(Root+FVector(0,0,3.7),2.35,3.8,Grass);
                }
            }
        }
    }
    for(int K=0;K<=11;++K)
    {
        double X=-222.+K*54.;
        M.Block({X,-737,1.84},10,193,.075,Tar);
        for(int J=0;J<4;++J)
            for(int D=-1;D<=1;++D)
                M.Block({X,-806.+J*46.+D*9.,1.915},.15,4.,.015,Paint);
    }
    M.Flush(Owner,Mat,true);
    // Continuous planted ground below the existing raised streets and footways.
    // The channel ends further seaward. Do not extend fill into the river.
    for(int I=0;I<10;++I)
    {
        const double X=-171.+60.*I;
        M.Block(FVector(X,-79,1.73),60,580,.115,FColor(26+I%3,42+I%4,16));
    }
    // East neighbourhood. A curving boulevard encloses two parks, with side
    // walks and perpendicular paths joining the older residential streets.
    auto Avenue=[](double Y){return 218.+17.*FMath::Sin(.016*Y);};
    for(int K=0;K<139;++K)
    {
        double Y=-366+4*K;
        auto Ribbon=[&](double L,double R,double H,FColor C)
        {
            double A=Avenue(Y),B=Avenue(Y+4);
            M.Face({A+L,Y,H},{A+R,Y,H},{B+R,Y+4,H},{B+L,Y+4,H},C);
        };
        Ribbon(-5,5,1.91,Tar);
        if(K%2==0) Ribbon(-.07,.07,1.926,Paint);
        for(int S:{-1,1})
        {
            Ribbon(S*6.25-1.25,S*6.25+1.25,2.03,Path);
            Ribbon(S*4.54-.06,S*4.54+.06,1.925,Paint);
            if(K%7==1)
            {
                M.Block({Avenue(Y)+S*6.,Y,2.03},.14,.14,5.,Metal);
                M.Block({Avenue(Y)+S*5.6,Y,7.03},1.,.26,.09,Paint);
            }
        }
    }
    for(double Y:{-242.,-64.,74.,144.})
    {
        double A=DistrictRoad::Centre(3,Y).X+6.,B=Avenue(Y)-7.;
        M.Block({(A+B)*.5,Y,1.85},B-A,3.,.11,Path);
    }
    for(int J=0;J<18;++J)
    {
        double Y=-343.+J*29.;
        for(int S:{-1,1})
        {
            double X=Avenue(Y)+S*(21.+M.R(0,5));
            if(J%5==3 || FMath::Abs(Y+64)<12 || FMath::Abs(Y-74)<12 || FMath::Abs(Y-144)<12)
            {
                for(int K=-1;K<=1;K++) M.Cluster({X+K*6,Y+6,3.1},3.,3.,Grass);
                continue;
            }
            Terrace(X,Y,2+J%3);
            M.Block({X-S*8.,Y,1.85},16.,2.1,.07,Path);
        }
    }
    M.Flush(Owner,Mat);
    // Service footways and planting strips shadow the raised traffic deck.
    for(double X:{-1.8,37.8})
    {
        M.Block(FVector(X,-147,1.74),12.4,413,.16,FColor(24,34,13));
        M.Block(FVector(X,-147,1.90),2.1,413,.03,Path);
        for(int J=0;J<28;++J)
        {
            double Y=-340+J*14;
            double S=X<0?-1.:1.;
            M.Block(FVector(X,Y,1.93),12.5,1.48,.025,Stone);
            M.Block(FVector(X+S*4.8,Y+7,1.89),.29,11,.78,Grass);
            if(J%3==1)
            {
                M.Block(FVector(X-1.7*S,Y+4,1.88),.52,1.84,.48,Stone);
                M.Block(FVector(X-1.94*S,Y+4,2.3),.09,1.84,.46,Metal);
            }
        }
    }
    for (double Edge : {5.95,30.05})
    {
        M.Block(FVector(Edge,28,1.74),2.1,758,.91,Stone);
        M.Block(FVector(Edge,28,2.65),2.08,758,.03,Path);
    }
    for (int Road=0; Road<4; ++Road)
    {
        auto Centre=[Road](double Y){return DistrictRoad::Centre(Road,Y);};
        auto Right=[Road](double Y){return DistrictRoad::Right(Road,Y);};
        const int Branch=(Road==0 || Road==3)?-1:1;
        const FVector Up(0,0,1);
        auto At=[&](double X,double Y,double H){return Centre(Y)+Right(Y)*X+Up*H;};
        auto Strip=[&](double A,double B,double Start,double End,double H,FColor Colour)
        {
            M.Face(At(A,Start,H),At(B,Start,H),At(B,End,H),At(A,End,H),Colour);
        };
        for(int J=0;J<208;++J)
        {
            double Y=-370+J*2;
            Strip(-4.3,4.3,Y,Y+2,0,Tar);
            if(J%4==0 && !DistrictRoad::Junction(Y,6)) Strip(-.065,.065,Y,Y+2,.018,Paint);
            for(int S:{-1,1})
            {
                if(S==Branch && DistrictRoad::Junction(Y+1,4.1)) continue;
                Strip(S*5.4-1.1,S*5.4+1.1,Y,Y+2,.15,Path);
                Strip(S*4.4-.10,S*4.4+.10,Y,Y+2,.16,Kerb);
                Strip(S*3.92-.055,S*3.92+.055,Y,Y+2,.012,Paint);
                for(double D:{4.3,6.5})
                    M.Face(At(S*D,Y,-.19),At(S*D,Y+2,-.19),At(S*D,Y+2,.15),At(S*D,Y,.15),Stone);
                // Short storm grates beside the gutter, slab joints in the walk.
                if(J%7==1)
                {
                    Strip(S*4.14-.12,S*4.14+.12,Y,Y+.7,.016,Metal);
                    for(int Bar=0;Bar<5;++Bar)
                        Strip(S*4.14-.11,S*4.14+.11,Y+.14*Bar,Y+.14*Bar+.043,.025,Stone);
                }
                Strip(S*5.4-1.,S*5.4+1.,Y,Y+.024,.16,Stone);
                if(J%15==3)
                {
                    FVector P=At(S*4.85,Y,.15);
                    M.Block(P,.12,.12,5.25,Metal);
                    M.Block(P+Up*5.21-Right(Y)*S*.56,1.31,.21,.12,Metal);
                    M.Block(P+Up*5.13-Right(Y)*S,.55,.26,.08,Paint);
                }
            }
        }
        // Connect the two pairs of residential roads. Use the tangents of
        // the existing kerbs at both ends so each intersection meets flush.
        for(double JY:{-90.,12.})
        {
            if(Road<2)
            {
                auto Link=[&](double T,double Offset)
                {
                    double Y=JY+Offset;
                    FVector A=At(4.3*Branch,Y,0);
                    FVector B=DistrictRoad::Centre(Road+2,Y)-DistrictRoad::Right(Road+2,Y)*4.3*Branch;
                    return FMath::Lerp(A,B,T)+Up*.004;
                };
                for(int K=0;K<12;++K)
                {
                    double A=K/12., B=(K+1)/12.;
                    M.Face(Link(A,-4),Link(B,-4),Link(B,4),Link(A,4),Tar);
                    if(K%2) M.Face(Link(A,-.07)+Up*.01,Link(B,-.07)+Up*.01,Link(B,.07)+Up*.01,Link(A,.07)+Up*.01,Paint);
                    for(int S:{-1,1})
                    {
                        auto Walk=[&](double T,double D){return Link(T,S*D)+Up*.15;};
                        M.Face(Walk(A,4),Walk(B,4),Walk(B,5.8),Walk(A,5.8),Path);
                        M.Face(Link(A,4*S),Link(B,4*S),Walk(B,4),Walk(A,4),Stone);
                    }
                }
            }
            FVector Pole=At(Branch*5.1,JY+6,.15);
            M.Block(Pole,.08,.08,2.34,Metal);
            M.Block(Pole+Up*1.74,.66,.09,.64,FColor(129,28,14));
            M.Block(Pole+Up*1.98,.48,.108,.14,Paint);
        }
        for(double Y:{-278.,-122.,-84.,-37.,18.})
            for(int J=-5;J<=5;++J) Strip(J*.7-.19,J*.7+.19,Y,Y+3,.026,Paint);
        // Kerb furniture is baked into the district batch, without actor ticks.
        for(double Y:{-128.,-83.,-44.,23.})
        {
            const int S=Y<-85.?1:-1;
            const FVector A=At(S*5.95,Y,.15);
            M.Block(A,.52,.59,1.06,FColor(12,31,29));
            M.Block(A+Up*.84,.55,.62,.15,Metal);
            M.Block(A+Up*1.06,.59,.66,.07,Stone);
            for(int K=-1;K<=1;++K)
            {
                FVector Post=At(S*4.65,Y+K*1.35,.15);
                M.Block(Post,.14,.14,.83,Metal);
                M.Block(Post+Up*.65,.15,.15,.08,Paint);
            }
        }
        // A grass verge and a few staggered gardens break the hardscape.
        for(int S:{-1,1})
        {
            for(double Y=-350+M.R(0,12);Y<36;)
            {
                const double W=M.R(8,15);
                const double Depth=M.R(8,12);
                Y+=W+M.R(4,10);
                if(Y>34) break;
                const double Front=M.R(7.7,10.4);
                const FVector Base=At(S*Front,Y,-.17);
                if(S==Branch && DistrictRoad::Junction(Base.Y,16.)) continue;
                if((Road==0 && S>0 && Base.X+Depth>-1.) || (Road==1 && S<0 && Base.X-Depth<35.)) continue;
                if(Y<-138 && (Road>=2 || (Road==1 && S>0)))
                {
                    if(Y<-330 || FMath::Abs(Y+245)<15.) continue;
                    // Narrow footprints further from the player. Keep a break for the greenway.
                    const FVector Lot=Base+Right(Y)*(S*7.);
                    if(W>11.) Terrace(Lot.X,Lot.Y,2+(int(-Y/18.)%2));
                    else M.Block(FVector(Lot.X,Lot.Y,1.75),12,W,.11,Grass);
                    continue;
                }
                if(Y>-19 && Road==0 && S>0) continue;
                const FVector In=Right(Y)*S, Along(-In.Y,In.X,0);
                // Connect each frontage to the footway. Break up lawn with a
                // driveway, a perimeter planting bed and a low return wall.
                const double Entry=Front-6.45;
                const FVector Door=Base+FVector(0,0,.163);
                const FVector DoorHalf=Along*(W*.23);
                const FVector Back=Door-In*Entry;
                M.Face(Back-DoorHalf,Door-DoorHalf,Door+DoorHalf,Back+DoorHalf,Path);
                const FVector BedEdge=Door+Along*(W*.48);
                const FVector Far=BedEdge+In*(Depth+.75);
                M.Face(BedEdge,Far,Far+Along*.42,BedEdge+Along*.42,FColor(12,23,7));
                for (int N=0;N<3;++N)
                    M.Block(BedEdge+In*(N*1.5)+Along*.17,.59,.59,.58,Grass);
                const FVector Patio=Door+In*(Depth+.6);
                M.Face(Patio-Along*(W*.46),Patio+In*1.8-Along*(W*.46),
                    Patio+In*1.8+Along*(W*.46),Patio+Along*(W*.46),Stone);
                auto P=[&](double D,double L,double H){return Base+In*D+Along*L+Up*H;};
                auto Box=[&](double D,double L,double H,double X,double B,double Z,FColor C)
                {
                    FVector A=P(D-X*.5,L-B*.5,H),U=In*X,VV=Along*B,T=Up*Z;
                    M.Face(A,A+U,A+U+T,A+T,C);
                    M.Face(A+U,A+U+VV,A+U+VV+T,A+U+T,C);
                    M.Face(A+U+VV,A+VV,A+VV+T,A+U+VV+T,C);
                    M.Face(A+VV,A,A+T,A+VV+T,C);
                    M.Face(A+T,A+U+T,A+U+VV+T,A+VV+T,C);
                };
                int Style=M.Seed.RandRange(0,4);
                if(Style==4 && M.R(0,1)<.41)
                {
                    Box(5,0,0,12,W,.27,Grass);
                    for(int J=-1;J<=1;++J) M.Cluster(P(M.R(3,7),J*3,1.23),2.,2.5,Grass);
                    continue;
                }
                const int Storeys=Style<2 ? M.Seed.RandRange(1,2) : M.Seed.RandRange(3,5);
                const double H=Storeys*3.12+.4;
                FColor Wall=Walls[M.Seed.RandRange(0,5)],Roof=Tile[M.Seed.RandRange(0,3)];
                Wall.A=(Style==2 || Style==4 || Wall.R>Wall.G+30)?64:128;
                // Set the glazing behind the outer face of the masonry piers.
                Box(Depth*.5,0,0,Depth,W,H,Wall);
                const FVector Core=P(Depth*.5,0,H);
                Breaker.Add(Core.X,Core.Y,FMath::Abs(In.X)*Depth+FMath::Abs(Along.X)*W,
                            FMath::Abs(In.Y)*Depth+FMath::Abs(Along.Y)*W,Core.Z);
                for(int Edge:{-1,1})
                {
                    Box(-.16,Edge*(W*.5-.23),.35,.39,.46,H-.35,Wall);
                    Box(Depth+.05,Edge*(W*.5-.29),.42,.24,.32,H-.42,Stone);
                    Box(-.21,Edge*(W*.5-.57),.42,.14,.13,H-.42,Metal);
                }
                if(Style>=2)
                {
                    Box(-.20,0,.34,.17,W-.87,2.48,Glass);
                    for(int K=-4;K<=4;++K)
                        Box(-.34,K*(W-.9)/8.,.34,.15,.105,2.55,Metal);
                    Box(-.35,0,2.21,.12,W-.8,.11,Metal);
                    Box(-.38,-W*.25,.29,.21,W*.19,2.0,Metal);
                    Box(-.51,-W*.25,.49,.09,W*.155,1.71,FColor(23,36,38,8));
                    Box(-.59,-W*.19,1.15,.08,.055,.64,Paint);
                    Box(-.76,W*.29,.32,.64,1.74,.53,Stone);
                    for(int K=-1;K<=1;++K)
                        M.Cluster(P(-.76,W*.29+K*.52,1.02),.38,.61,Grass);
                }
                Box(Depth*.5,0,.02,Depth+.56,W+.52,.44,Stone);
                Box(Depth*.5,0,H-.23,Depth+.39,W+.39,.22,Kerb);
                Box(Depth*.5,0,.018,Depth+2,W+1.2,.056,FColor(33,35,30));
                Box(-.95,0,.025,2.1,W,.22,Stone);
                Box(-.1,0,.24,.25,W,.4,Stone);
                Box(-.09,-W*.29,.25,.2,1.32,2.34,Metal);
                for(int F=0;F<Storeys;++F)
                {
                    const double Z=.98+F*3.12;
                    for(int Col=-1;Col<=1;++Col)
                    {
                        if(!F && (Style>=2 || Col==-1)) continue;
                        const double L=Col*W*.29;
                        Box(-.048,L,Z-.08,.105,W*.221,1.81,Metal);
                        Box(-.102,L,Z,.045,W*.205,1.61,Glass);
                        Box(-.163,L,Z+1.20,.10,W*.21,.06,Metal);
                        Box(-.16,L,Z+1.64,.36,W*.24,.14,Wall);
                        for(int Edge:{-1,1})
                            Box(-.15,L+Edge*W*.108,Z,.30,.105,1.64,Wall);
                        Box(-.156,L,Z,.085,.085,1.61,Kerb);
                        Box(-.10,L,Z-.12,.32,W*.22,.13,Kerb);
                    }
                    for(int Rear:{-1,1})
                    {
                        Box(Depth+.04,Rear*W*.235,Z,.1,W*.29,1.54,Glass);
                        Box(Depth+.11,Rear*W*.235,Z,.09,.12,1.55,Stone);
                        Box(Depth+.12,Rear*W*.235,Z-.09,.28,W*.32,.13,Kerb);
                    }
                    if(Style==3 && F>0)
                    {
                        Box(-.60,0,Z-.64,1.26,W*.86,.18,Stone);
                        Box(-1.19,0,Z-.48,.1,W*.86,.82,Glass);
                        Box(-1.19,0,Z+.34,.14,W*.86,.08,Metal);
                    }
                    for(int Side:{-1,1})
                    {
                        for(int Pane:{-1,0,1})
                            Box(Depth*(.5+.25*Pane),Side*W*.5,Z,.167*Depth,.12,1.44,Glass);
                        Box(Depth*.5,Side*(W*.5+.06),Z-.14,.76*Depth,.31,.14,Stone);
                    }
                }
                // Street-facing bay with a continuous cornice and projecting upper floor.
                if(Style==4 || Style==2)
                {
                    double Span=W*.27;
                    double Offset=Style==2?W*.28:0.;
                    Box(-.45,Offset,3.38,1.03,Span,H-3.35,Wall);
                    for(int Floor=1;Floor<Storeys;++Floor)
                    {
                        double Z=.98+Floor*3.12;
                        Box(-.992,Offset,Z,.08,Span*.90,1.86,Glass);
                        Box(-1.04,Offset,Z-.18,.29,Span+.13,.18,Stone);
                        for(double J:{-.26,.0,.26})
                            Box(-1.06,Offset+J*Span,Z,.13,.084,1.85,Kerb);
                    }
                    Box(-.53,Offset,H,1.35,Span+.24,.30,Kerb);
                }
                // Garden-side stair tower and service balconies face the avenue.
                if(Style>=2)
                {
                    Box(Depth+.45,0,.18,1.05,W*.18,H+.81,Wall);
                    for(int Floor=0;Floor<Storeys;++Floor)
                    {
                        double Z=1.03+Floor*3.12;
                        Box(Depth+1.,0,Z,.08,W*.105,1.74,Glass);
                        Box(Depth+1.05,0,Z+.76,.10,W*.12,.11,Stone);
                        if(Floor && Style!=2)
                        {
                            Box(Depth+.63,-W*.265,Z-.59,1.33,W*.34,.17,Kerb);
                            Box(Depth+1.25,-W*.265,Z-.42,.08,W*.34,.83,Glass);
                            Box(Depth+1.25,-W*.265,Z+.41,.10,W*.34,.08,Metal);
                            for(int End:{-1,1})
                                Box(Depth+.63,W*(-.265+End*.17),Z-.42,1.32,.08,.91,Stone);
                        }
                    }
                }
                if(Style<2)
                {
                    // Roof eaves, front porch and rainwater downpipe.
                    Box(-.66,-W*.29,2.62,1.6,2.4,.17,Roof);
                    for(int Side:{-1,1})
                        Box(-1.18,-W*.29+Side*.96,.25,.14,.16,2.4,Kerb);
                    Box(-.21,0,H-.12,.53,W+.72,.16,Metal);
                    Box(Depth+.21,0,H-.12,.53,W+.72,.16,Metal);
                    const double E=W*.5+.35;
                    for(int Side:{-1,1})
                    {
                        double D=Side<0?-.36:Depth+.36;
                        M.Face(P(D,Side*E,H),P(D,-Side*E,H),P(Depth*.5,-Side*E,H+2.8),P(Depth*.5,Side*E,H+2.8),Roof);
                        FVector Peak=P(Depth*.5,Side*W*.5,H+2.8);
                        M.Face(P(0,Side*W*.5,H),P(Depth,Side*W*.5,H),Peak,Peak,Wall);
                    }
                    Box(Depth*.39,W*.22,H+.4,.8,.92,3,Stone);
                    Box(Depth*.39,W*.22,H+3.4,1.02,1.13,.14,Metal);
                    Box(Depth*.5,0,H+2.75,.25,W+.84,.16,Roof);
                    // Standing seams run down each roof slope.
                    for(double L=-W*.5;L<W*.5;L+=.85)
                        for(int End:{-1,1})
                        {
                            const double Edge=End<0?-.36:Depth+.36;
                            M.Face(P(Edge,L,H+.03),P(Edge,L+.045,H+.03),
                                   P(Depth*.5,L+.045,H+2.83),P(Depth*.5,L,H+2.83),Metal);
                        }
                }
                else
                {
                    Box(Depth*.5,0,H,Depth+.45,W+.45,.3,Stone);
                    Box(Depth*.64,W*.16,H+.30,3,3.5,1.8,Wall);
                    for(int Side:{-1,1})
                    {
                        Box(Depth*.5,Side*(W*.5-.10),H+.30,Depth,.19,.48,Stone);
                        Box(Depth*(.5+.49*Side),0,H+.30,.19,W,.48,Stone);
                    }
                    if(Style==3)
                    {
                        Box(Depth*.5,0,H+.3,Depth*.72,W*.76,2.42,Glass);
                        Box(Depth*.5,0,H+2.72,Depth*.76,W*.79,.26,Kerb);
                    }
                    Box(Depth*.31,-W*.23,H+.30,1.6,1.1,.85,Kerb);
                    FColor Accent=Canvas[M.Seed.RandRange(0,3)];
                    Box(-.86,0,2.87,1.79,W*.97,.28,Accent);
                    for(int K=-5;K<=5;++K)
                        Box(-1.77,K*W*.085,2.81,.065,W*.04,.32,Kerb);
                    Box(-1.03,-W*.37,3.48,2.1,.11,.11,Metal);
                    Box(-1.76,-W*.37,3.16,.62,.19,.51,Accent);
                }
            }
        }
        M.Flush(Owner,Mat,true);
    }

    // Ten occupied levels below the playable penthouse. Keep glazing and
    // projecting balconies below the player's sill.
    for(int Floor=0;Floor<10;++Floor)
    {
        double Z=1.8+3.11*Floor;
        M.Block({0,0,Z},6.94,6.94,.23,Kerb);
        M.Block({0,0,Z+.23},6.52,6.52,2.88,Walls[2]);
        for(int S:{-1,1})
        {
            auto Panel=[&](double U,double V,double H,double W,double D,double Height,FColor C)
            {
                M.Block({U,S*V,Z+H},W,D,Height,C);
                M.Block({S*V,U,Z+H},D,W,Height,C);
            };
            Panel(0,3.29,.54,5.12,.09,1.98,FColor(37,65,76,8));
            Panel(0,3.36,.23,6.48,.22,.34,Walls[4]);
            Panel(0,3.36,2.53,6.48,.22,.58,Walls[4]);
            for(int K=-2;K<=2;++K)
                Panel(K*1.31,3.36,.23,K==0?.25:.09,.16,2.88,Metal);
            for(int Edge:{-1,1}) Panel(Edge*2.94,3.34,.23,.76,.24,2.88,Walls[4]);
            if(Floor)
            {
                double U=Floor%2?1.22:-1.22;
                Panel(U,3.82,0,3.,1.12,.21,Path);
                Panel(U,4.31,.21,3.,.075,.88,Glass);
                Panel(U,4.31,1.09,3.,.09,.07,Metal);
                for(int End:{-1,1}) Panel(U+End*1.46,3.82,.21,.08,1.05,.94,Kerb);
            }
            else Panel(0,3.85,2.76,5,1.3,.16,Stone);
        }
    }
    M.Flush(Owner,Mat,true);

    // Keep traffic on its original datum. Sample one grade for terrain,
    // carriageways and foundations, with a flat transition at the viaduct.
    auto Grade=[](double X,double Y)
    {
        double T=FMath::SmoothStep(206.,379.,Y)*FMath::SmoothStep(16.,118.,FMath::Abs(X-18.));
        return 1.85+T*(10.+5.*FMath::Sin(.021*X+.012*Y)+4.*FMath::Cos(.031*Y));
    };
    auto Ground=[&](double X,double Y,double H){return FVector(X,Y,Grade(X,Y)+H);};
    for(int X=-440;X<420;X+=4)
        for(int Y=144;Y<508;Y+=4)
            M.Face(Ground(X,Y,.006),Ground(X+4,Y,.006),Ground(X+4,Y+4,.006),Ground(X,Y+4,.006),FColor(28,42,17));
    M.Flush(Owner,Mat,true);
    auto Spine=[&](int Road,double Y)
    {
        if(Road==4) return Avenue(Y);
        if(Road>=5) return (Road==5?-195.:Road==6?323.:Road==7?-296.:-394.)+17.*FMath::Sin(.024*Y);
        double X=DistrictRoad::Centre(Road,Y).X;
        return Road==3? X+36.*FMath::SmoothStep(46.,96.,Y):X;
    };
    // Western residential belt. Leave a gap to the upstream river mouth.
    M.Block({-326,-112,1.74},252,512,.108,FColor(26,39,18));
    for(int Road=0;Road<9;++Road)
    {
        int Start=Road==4?190:Road>=5?-360:46;
        for(int Y=Start;Y<432;Y+=2)
        {
            auto Point=[&](double U,double V,double H)
            {
                FVector P(Spine(Road,V)+U,V,0);
                if(Y==46 && V==46 && Road<4) P=DistrictRoad::Centre(Road,V)+DistrictRoad::Right(Road,V)*U;
                return Ground(P.X,P.Y,H);
            };
            auto Strip=[&](double A,double B,double H,FColor C)
            {
                M.Face(Point(A,Y,H),Point(B,Y,H),Point(B,Y+2,H),Point(A,Y+2,H),C);
            };
            bool Crossing=FMath::Abs(Y-204)<7 || FMath::Abs(Y-314)<7 || Y>=426;
            Strip(-4.3,4.3,.06,Tar);
            if(!Crossing)
            {
                if(Y%8==0) Strip(-.08,.08,.08,Paint);
                for(int S:{-1,1}) Strip(5.3*S-1,5.3*S+1,.09,Kerb);
            }
        }
        for(int Y=Start+15;Y<419;Y+=26)
        {
            if(FMath::Abs(Y-204)<16 || FMath::Abs(Y-314)<16) continue;
            for(int S:{-1,1})
            {
                if((Road>=7 || Road==5 || (Road==2 && S<0)) &&
                    (FMath::Abs(Y+270)<14 || FMath::Abs(Y+170)<14 || FMath::Abs(Y+78)<14 ||
                     FMath::Abs(Y-26)<14 || FMath::Abs(Y-129)<14)) continue;
                double X=Spine(Road,Y)+S*M.R(18,21);
                if(FMath::Abs(X-18)<24 || (FMath::Abs(X-127)<24 && FMath::Abs(Y-105)<25)) continue;
                double Z=Grade(X,Y);
                if(M.R(0,1)<.21)
                {
                    if(Y<185)
                    {
                        M.Block({X,double(Y),1.85},20,21,.026,FColor(18,34,10));
                        M.Block({X-S*7.,double(Y),1.88},1.8,21,.05,Path);
                        M.Block({X-S*10.,double(Y),1.88},6,1.6,.05,Path);
                        for(int Bench:{-1,1})
                        {
                            M.Block({X-S*5.,Y+Bench*5.,1.92},.66,2.2,.38,FColor(57,35,18));
                            M.Block({X-S*4.7,Y+Bench*5.,2.3},.1,2.2,.44,FColor(57,35,18));
                        }
                    }
                    for(int J=-1;J<=1;++J) M.Cluster({X,Y+J*5.,Z+1.4},3.,4.,Grass);
                    continue;
                }
                int First=M.V.Num();
                Terrace(X,Y,M.Seed.RandRange(2,5));
                Breaker.Lots.Last().Roof+=Z-1.7;
                for(int K=First;K<M.V.Num();++K) M.V[K].Z+=100*(Z-1.7);
                M.Block({X,double(Y),Z-2.6},13,12,2.65,Stone);
                M.Block({X-S*11.,double(Y),Z-.44},10,2,.56,Path);
                if(Y<155)
                {
                    M.Block({X,double(Y)+10,1.86},21,.48,1.03,Grass);
                    M.Block({X+S*12.,double(Y),1.86},.4,20,.95,Grass);
                    M.Block({X+S*13.,double(Y),1.855},5,18,.05,Stone);
                }
            }
        }
        M.Flush(Owner,Mat,true);
    }
    // A planted pedestrian greenway through the wide eastern blocks.
    for(int J=0;J<26;++J)
    {
        double Y=-335.+J*20.;
        double X=(Spine(4,Y)+Spine(6,Y))*.5;
        double Next=(Spine(4,Y+20)+Spine(6,Y+20))*.5;
        M.Face({X-1.6,Y,1.91},{X+1.6,Y,1.91},{Next+1.6,Y+20,1.91},{Next-1.6,Y+20,1.91},Path);
        for(int S:{-1,1})
        {
            double Width=FMath::Abs(X-Spine(S<0?4:6,Y));
            if(Width<40.) continue;
            M.Block({X+S*6.,Y,1.86},8,1.8,.05,Path);
            M.Block({X+S*10.,Y+9,1.86},16,.48,1.,Grass);
            M.Cluster({X+S*5.,Y+5,3.25},2.4,3.6,Grass);
            if(Width>51. && J%3!=1) Terrace(X+S*14.,Y,M.Seed.RandRange(2,3));
        }
    }
    // West cross streets and planted footpaths between terraces.
    for(int Y:{-270,-170,-78,26,129})
    {
        double A=Spine(8,Y), B=Spine(2,Y);
        M.Block({(A+B)*.5,double(Y),1.85},B-A,7.,.09,Tar);
    }
    for(int Y:{-360,204,314,432})
    {
        double A=Spine(8,Y)-4.3,B=Spine(6,Y)+4.3;
        auto Link=[&](double X,double V)
        {
            double Ramp=.76*(1.-FMath::SmoothStep(11.,27.,FMath::Abs(X-18.)));
            return Ground(X,V,.11+Ramp);
        };
        for(double X=A;X<B;X+=2)
        {
            double End=FMath::Min(X+2,B);
            M.Face(Link(X,Y-4),Link(End,Y-4),Link(End,Y+4),Link(X,Y+4),Tar);
        }
    }
    M.Flush(Owner,Mat,true);

    // Extend inland ground beyond the playable districts. Two rings of
    // ridges close the horizon but leave the seaward approach unobstructed.
    M.Block({0,740,-4},2500,480,5.73,Grass);
    M.Block({738,-200,-4},640,1450,5.72,Grass);
    M.Block({-771,400,-4},680,1100,5.71,Grass);
    for(int Side:{-1,0,1})
    {
        auto Hill=[&](int K,int D)
        {
            double Along=-1250.+K*25.;
            double Dist=(Side==0?508.:Side<0?630.:424.)+D*82.;
            double Z=1.7+D*(16.+3.5*FMath::Sin(.145*K+.15*D)+2.6*FMath::Cos(.31*K)+.75*FMath::Sin(.54*K));
            return Side==0?FVector(Along,Dist,Z):FVector(Side*Dist,Along*Side,Z);
        };
        for(int J=0;J<100;++J) for(int D=0;D<8;++D)
        {
            FColor C(20+D*3,37+D*2,29+D*4);
            if(Side==0) M.Face(Hill(J,D),Hill(J+1,D),Hill(J+1,D+1),Hill(J,D+1),C);
            else M.Face(Hill(J+1,D),Hill(J,D),Hill(J,D+1),Hill(J+1,D+1),C);
            for(int I=M.N.Num()-4;I<M.N.Num();++I)
                M.N[I]=(M.N[I]+4.*FVector::UpVector).GetSafeNormal();
        }
    }
    M.Flush(Owner,Mat);
    // Distant apartment estates, stepped massing with shared podiums.
    for(int Side:{-1,0,1})
    {
        for(int K=0;K<40;++K)
        {
            double Along=-620.+K*29.;
            if(!Side && K%7==2) continue;
            double X=Side?Side*(Side>0?392.:480.)+M.R(-6,6):Along;
            double Y=Side?Along:465.+M.R(-8,9);
            if(Side<0 && Y<-378.) continue;
            int Floors=M.Seed.RandRange(9,24);
            double Z=Side?1.7:Grade(X,Y);
            M.Block({X,Y,Z-5},24,22,5+3.*Floors,Walls[K%6]);
            for(int F=1;F<Floors;F+=2)
                M.Block({X,Y,Z+3*F},24.18,22.18,2.3,Glass);
            M.Block({X+3,Y,Z+3*Floors},10,13,3,Stone);
        }
        M.Flush(Owner,Mat);
    }
    // Infill existing lots using both curbs as constraints.
    for(int Road=0;Road<7;++Road)
    {
        for(int Y=Road==4?-340:54;Y<401;Y+=26)
        {
            if(FMath::Abs(Y-204)<17 || FMath::Abs(Y-314)<17 || (Road==3 && Y<143)) continue;
            for(int S:{-1,1})
            {
                double X=Spine(Road,Y)+S*18.;
                if(FMath::Abs(X-18.)<27. || (FMath::Abs(X-127)<32 && FMath::Abs(Y-105)<33)) continue;
                bool Clear=true;
                for(const auto& Lot:Breaker.Lots)
                    if(FMath::Abs(Lot.Centre.X-X)<Lot.HalfWidth+9.6 && FMath::Abs(Lot.Centre.Y-Y)<Lot.HalfDepth+8.1){Clear=false;break;}
                if(!Clear) continue;
                int First=M.V.Num();
                Terrace(X,Y,M.Seed.RandRange(5,10));
                const double DZ=Grade(X,Y)-1.7;
                for(int I=First;I<M.V.Num();++I) M.V[I].Z+=100*DZ;
                Breaker.Lots.Last().Roof+=DZ;
            }
        }
        M.Flush(Owner,Mat,true);
    }
    // Fit additional tenements between existing footprints and road reserves.
    for(int Row=0;Row<39;++Row)
    {
        int Count=0;
        double Y=-339.+Row*19.;
        if(FMath::Abs(Y-204.)<18 || FMath::Abs(Y-314.)<18 || FMath::Abs(Y-12.)<14 || FMath::Abs(Y+90.)<14) continue;
        for(double X=-209.+M.R(0,18);X<370.;X+=20.5)
        {
            if(FMath::Abs(X-18.)<23 || (FMath::Abs(X-127.)<28 && FMath::Abs(Y-105.)<28)
                || (FMath::Abs(X)<19 && FMath::Abs(Y)<19)) continue;
            bool Clear=true;
            for(int Road=0;Road<7;++Road)
                if(FMath::Abs(Spine(Road,Y)-X)<18.) Clear=false;
            if(!Clear) continue;
            for(const auto& Lot:Breaker.Lots)
                if(FMath::Abs(Lot.Centre.X-X)<Lot.HalfWidth+10 && FMath::Abs(Lot.Centre.Y-Y)<Lot.HalfDepth+8.2){Clear=false;break;}
            if(!Clear) continue;
            int First=M.V.Num();
            Terrace(X,Y,Y<96?M.Seed.RandRange(4,6):M.Seed.RandRange(6,11));
            double DZ=Y>46?Grade(X,Y)-1.7:0.;
            for(int I=First;I<M.V.Num();++I) M.V[I].Z+=100*DZ;
            Breaker.Lots.Last().Roof+=DZ;
            ++Count;
        }
        if(Count) M.Flush(Owner,Mat,true);
    }
    // Small groups on the verges, kept outside the building footprints.
    if(Tree)
    {
        auto* AvenueTrees=NewObject<UInstancedStaticMeshComponent>(Owner);
        AvenueTrees->SetStaticMesh(Tree);
        AvenueTrees->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        AvenueTrees->SetCanEverAffectNavigation(false);
        AvenueTrees->SetCastShadow(false);
        AvenueTrees->SetCullDistances(30000,41000);
        AvenueTrees->RegisterComponent();
        Owner->AddInstanceComponent(AvenueTrees);
        const auto Box=Tree->GetBoundingBox();
        FRandomStream Seed(184);
        for(int Road=0;Road<7;++Road) for(int Side:{-1,1})
        for(double Y=Road<4?-328.:65.;Y<355.;Y+=Seed.FRandRange(17,34))
        {
            if(DistrictRoad::Junction(Y,10.) || FMath::Abs(Y-204.)<11 || FMath::Abs(Y-314.)<11) continue;
            const double X=Spine(Road,Y)+Side*8.1;
            if(FMath::Abs(X-18.)<15. || (FMath::Abs(X-127.)<18 && FMath::Abs(Y-105.)<18)) continue;
            bool Free=true;
            for(const auto& Lot:Breaker.Lots)
                if(FMath::Abs(X-Lot.Centre.X)<Lot.HalfWidth+2.6 && FMath::Abs(Y-Lot.Centre.Y)<Lot.HalfDepth+2.6){Free=false;break;}
            if(!Free) continue;
            double Size=Seed.FRandRange(530,950)/FMath::Max(1.,Box.GetSize().Z);
            AvenueTrees->AddInstance(FTransform(FRotator(0,Seed.FRandRange(0,360),0),
                FVector(X*100,Y*100,(Y>46?Grade(X,Y):1.7)*100-Box.Min.Z*Size-8),FVector(Size)));
        }
        UE_LOG(LogTemp,Display,TEXT("Verge trees %d"),AvenueTrees->GetInstanceCount());
    }
    // Sunset print in the recessed frame above the headboard.
    for(int I=0;I<96;++I)
    {
        double A=-.392+.784*I/96., B=A+.784/96.;
        auto Band=[&](double L,double R,double U,double V,FColor C){
            M.Face({-2.825,A,34.79+L},{-2.825,B,34.79+R},{-2.825,B,34.79+V},{-2.825,A,34.79+U},C);
        };
        auto Coast=[](double X){return .28*FMath::Abs(X)-.052+.024*FMath::Sin(21.*X)+.01*FMath::Cos(44.*X);};
        auto Sun=[](double X){return FMath::Sqrt(FMath::Max(0.,.0064-FMath::Square(X+.12)));};
        Band(-.223,-.223,-.065,-.065,FColor(16,64,74));
        Band(-.065,-.065,Coast(A),Coast(B),FColor(18,32,48));
        double L=FMath::Max(Coast(A),.075-Sun(A)),R=FMath::Max(Coast(B),.075-Sun(B));
        Band(Coast(A),Coast(B),L,R,FColor(231,84,29));
        if(Sun(A)+Sun(B)>0.) Band(L,R,.075+Sun(A),.075+Sun(B),FColor(255,222,137));
        Band(FMath::Max(L,.075+Sun(A)),FMath::Max(R,.075+Sun(B)),.223,.223,FColor(209,72,33));
    }
    M.Flush(Owner,Mat);
    // Narrow streetside shops with blade signs, service lines and transformers.
    for(int Road=0;Road<4;++Road) for(int Side:{-1,1})
    {
        FVector Previous;
        for(int K=0;K<24;++K)
        {
            double Y=-341+K*16.5;
            if(DistrictRoad::Junction(Y,6.)) continue;
            FVector Mast=DistrictRoad::Centre(Road,Y)+DistrictRoad::Right(Road,Y)*5.7*Side;
            M.Block(Mast,.18,.18,8.2,Metal);
            M.Block(Mast+FVector(0,0,7.85),1.9,.14,.16,Stone);
            if(K%4==2) M.Block(Mast+FVector(0,0,5.85),.67,.52,.96,Stone);
            if(K%4==1)
            {
                // Wayfinding plates with a reflective direction arrow.
                FVector Sign=Mast+FVector(-Side*.83,0,3.92);
                M.Block(Sign,1.95,.11,.63,FColor(6,49,57));
                M.Block(Sign+FVector(0,0,.29),1.56,.15,.07,Paint);
                for(int D:{-1,1}) for(int J=0;J<4;++J)
                    M.Block(Sign+FVector(Side*(.73-.06*J),0,.29+D*.055*J),.08,.16,.075,Paint);
            }
            if(K) for(double Lane:{-.76,0.,.76})
            {
                auto Wire=[&](double T){return FMath::Lerp(Previous,Mast,T)+FVector(Lane,0,8.-2.8*T*(1.-T));};
                for(int J=0;J<6;++J)
                {
                    FVector A=Wire(J/6.),B=Wire((J+1)/6.),U(.036,0,.043);
                    M.Face(A,B,B+U,A+U,Metal);
                    M.Face(B,A,A+U,B+U,Metal);
                }
            }
            Previous=Mast;
        }
    }
    for(const auto& Lot:Breaker.Lots)
    {
        if(Lot.Centre.Y < -350 || Lot.Centre.Y>190 || Lot.Roof<12) continue;
        int K=FMath::Abs(int(Lot.Centre.X*3+Lot.Centre.Y));
        if(K%19!=0) continue;
        double X=Lot.Centre.X+Lot.HalfWidth*.69,Y=Lot.Centre.Y-Lot.HalfDepth-.78;
        M.Block({X,Y,5.6},.32,1.56,3.3,Metal);
        M.Block({X,Y,5.69},.39,1.42,3.1,K%2?FColor(212,45,18):FColor(11,137,143));
        for(int J=0;J<4;++J) M.Block({X,Y,6.+J*.68},.41,.84,.16,Paint);
    }
    M.Flush(Owner,Mat,true);
    // Shared emissive batches. Shopfronts face the nearest curb, with a
    // steaming bowl or a coffee cup over the awning. No per-shop lights.
    FHarbourBatch Tubes[3];
    const TCHAR* Colours[]={TEXT("Cyan"),TEXT("Amber"),TEXT("Magenta")};
    int Shops=0;
    TArray<double> SignPositions[4];
    int Lit=0;
    for(const auto& Lot:Breaker.Lots)
    {
        const double Y=Lot.Centre.Y;
        if(Y< -345 || Y>44 || DistrictRoad::Junction(Y,9.)) continue;
        for(int Road=0;Road<4;++Road)
        {
            double Gap=DistrictRoad::Centre(Road,Y).X-Lot.Centre.X;
            double Walk=FMath::Abs(Gap)-Lot.HalfWidth;
            if(Walk<7.7 || Walk>17.) continue;
            double S=Gap>0?1.:-1.;
            double X=Lot.Centre.X+S*Lot.HalfWidth;
            int Kind=Shops++%3;
            auto& Tube=Tubes[Kind];
            M.Block({X+S*.84,Y,4.68},1.72,7.4,.23,Kind==1?FColor(132,33,12):FColor(12,43,44));
            // Retain the awnings, reserve illuminated blades for landmarks.
            if(Lit>=10 || SignPositions[Road].ContainsByPredicate([Y](double Other){return FMath::Abs(Y-Other)<112.;})) break;
            SignPositions[Road].Add(Y);
            ++Lit;
            M.Block({X+S*1.22,Y,5.35},2.52,.22,2.24,Metal);
            Tube.Block({X+S*1.68,Y,4.73},.07,7.35,.07,Paint);
            auto Stroke=[&](double U,double Z,double W,double H){
                Tube.Block({X+S*(1.27+U),Y,5.35+Z},W,.27,H,Paint);
            };
            for(int J=0;J<4;++J) Stroke(0,.34+.13*J,Kind==1?.94:.64+.23*J,.14);
            if(Kind==1) Stroke(.56,.48,.29,.33);
            Stroke(0,.93,1.53,.08);
            for(int J=-1;J<=1;++J) for(int I=0;I<6;++I)
                Stroke(.35*J+.06*FMath::Sin(1.3*I+J),1.18+.1*I,.105,.113);
            for(int J:{-1,1}) M.Block({X+S*.09,Y+J*3.,1.8},.18,.19,2.9,Metal);
            break;
        }
    }
    M.Flush(Owner,Mat);
    for(int J=0;J<3;++J)
    {
        FString Asset=FString::Printf(TEXT("/Game/Materials/MI_Neon_%s.MI_Neon_%s"),Colours[J],Colours[J]);
        auto* Neon=LoadObject<UMaterialInterface>(nullptr,*Asset);
        if(Tubes[J].V.Num()) Tubes[J].Flush(Owner,Neon?Neon:Mat);
    }
    UE_LOG(LogTemp,Display,TEXT("Harbour storefronts %d, illuminated %d"),Shops,Lit);
    // Timber jetty along the sheltered bank.
    for(int K=0;K<70;++K)
        M.Block({-333.+K*.5,-499.,1.93},.485,3.,.22,FColor(83,48,24));
    for(int K=0;K<8;++K) for(int S:{-1,1})
        M.Block({-333.+K*5.,-499.+S*1.35,-3},.34,.34,5.7,Stone);
    // Stairwell door and side window. Coordinates relative to roof deck.
    auto Trim=[&](double X,double Y,double Z,double W,double D,double H,FColor C)
    {M.Block({127+X,105+Y,33.89+Z},W,D,H,C);};
    Trim(4.75,3.67,.03,1.21,.08,2.16,FColor(23,44,45));
    for(int S:{-1,1}) Trim(4.75+S*.63,3.61,0,.085,.15,2.23,Kerb);
    Trim(4.75,3.61,2.16,1.33,.12,.07,Kerb);
    Trim(4.75,3.61,1.29,.76,.06,.65,Metal);
    Trim(4.75,3.57,1.34,.67,.04,.55,Glass);
    Trim(5.19,3.55,.92,.12,.13,.26,Metal);
    Trim(5.11,3.46,1.02,.26,.065,.05,Paint);
    for(int J=0;J<5;++J) Trim(4.75,3.59,.21+J*.065,.68,.08,.035,Stone);
    Trim(2.91,6.8,1.02,.11,1.82,1.5,Glass);
    for(int J=-1;J<=1;++J) Trim(2.83,6.8+J*.89,1.,.1,.055,1.55,Kerb);
    for(double Z:{.97,1.78,2.49}) Trim(2.82,6.8,Z,.19,1.91,.06,Kerb);
    Trim(2.75,5.48,0,.13,.13,2.8,Metal);
    M.Flush(Owner,Mat,true);
}
