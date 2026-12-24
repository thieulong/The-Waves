#pragma once

#include "CoreMinimal.h"

// Metres in the same XY plane as the surface. Built once from generated
// lots, then read concurrently by ocean rows. No actor queries per vertex.
struct FUrbanBreaker
{
    struct FLot
    {
        FVector2D Centre;
        double HalfWidth, HalfDepth, Roof;
    };
    TArray<FLot> Lots;
    TArray<TArray<int32>> Cells;
    static constexpr int32 Columns=40, Rows=48;
    static int32 Col(double X){return FMath::FloorToInt((X+704.)/32.);}
    static int32 Row(double Y){return FMath::FloorToInt((Y+960.)/32.);}

    void Add(double X,double Y,double Width,double Depth,double Roof)
    {
        if(Cells.IsEmpty()) Cells.SetNum(Columns*Rows);
        const int32 Id=Lots.Add(FLot{{X,Y},Width*.5,Depth*.5,Roof});
        for(int32 B=FMath::Max(0,Row(Y-Depth*.5-12));B<=FMath::Min(Rows-1,Row(Y+Depth*.5+32));++B)
            for(int32 A=FMath::Max(0,Col(X-Width*.5-11));A<=FMath::Min(Columns-1,Col(X+Width*.5+11));++A)
                Cells[B*Columns+A].Add(Id);
    }

    struct FResponse
    {
        double Head=0., Shadow=0., Foam=0., Jet=0.;
    };

    FResponse Sample(FVector2D P,double Elevation,double Speed,double Rise,double Time) const
    {
        FResponse Out;
        int32 A=Col(P.X), B=Row(P.Y);
        if(A<0 || B<0 || A>=Columns || B>=Rows || Cells.IsEmpty()) return Out;
        const double Pressure=FMath::Min(4.,Speed*Speed/19.62);
        for(int32 Id:Cells[B*Columns+A])
        {
            const FLot& Lot=Lots[Id];
            const FVector2D D=P-Lot.Centre;
            const double Front=D.Y+Lot.HalfDepth, Rear=D.Y-Lot.HalfDepth;
            const double Side=FMath::Abs(D.X)-Lot.HalfWidth;
            if(Side>=11. || Front<=-12. || Rear>=32.) continue;
            // A flooded roof ceases to obstruct flow. Dissipate the
            // stagnation head at corners and draw out a pair of shear lines.
            const double Block=1.-FMath::SmoothStep(Lot.Roof-1.,Lot.Roof+4.,Elevation);
            if(Block<=0.) continue;
            const double Bow=Block*(1.-FMath::SmoothStep(0.,12.,FMath::Abs(Front)))
                *(1.-FMath::SmoothStep(-1.,6.,Side));
            const double Wake=Block*FMath::SmoothStep(-6.,3.,Rear)*(1.-FMath::SmoothStep(3.,32.,Rear));
            const double Flank=Block*FMath::SmoothStep(-10.,0.,Front)*(1.-FMath::SmoothStep(0.,24.,Rear))
                *(1.-FMath::SmoothStep(0.,8.,FMath::Abs(Side-1.)));
            const double Jet=Flank*FMath::Clamp(D.X*.24,-1.,1.);
            if(FMath::Abs(Jet)>FMath::Abs(Out.Jet)) Out.Jet=Jet;
            const double Eddy=.5+.5*FMath::Sin(.46*Rear-Time*2.7+Lot.Centre.X*.29);
            Out.Head=FMath::Max(Out.Head,Pressure*(Bow+.28*Flank*Eddy));
            Out.Shadow=FMath::Max(Out.Shadow,Wake*(1.-FMath::SmoothStep(-2.,5.,Side))*
                FMath::Min(4.,.22*FMath::Max(0.,Rise)+.24*Pressure));
            Out.Foam=FMath::Max(Out.Foam,FMath::Max(Bow,Flank*(.46+.54*Eddy)+.35*Wake));
        }
        return Out;
    }
};
