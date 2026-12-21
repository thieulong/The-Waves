#include "ProceduralMeshComponent.h"
#include "Traffic/DistrictRoad.h"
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

void BuildHarbour(AActor* Owner)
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
            FColor Surface[]={Stone,Stone,Grass,Path,Grass,Grass};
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
        double Height=3.2*Floors;
        M.Block(FVector(X,Y,1.7),W,Depth,Height,Brick);
        M.Block(FVector(X,Y,1.7+Height),W+.5,Depth+.5,.35,Stone);
        M.Block(FVector(X+2,Y-2,2.+Height),4,3,1.6,Path);
        // Recess the top floor of taller terraces and break up the ribbon glazing.
        if(Floors>=4)
        {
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
}
