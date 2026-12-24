#pragma once
#include "CoreMinimal.h"

namespace DistrictRoad
{
    constexpr double Grade = 1.91;
    inline FVector Centre(int Road,double Y)
    {
        constexpr double Origins[]={-29,59,-98,126};
        return FVector(Origins[Road]+8.*FMath::Sin(Y*.027+Road*1.86)+3.1*FMath::Sin(Y*.054+Road),Y,Grade);
    }
    inline FVector Right(int Road,double Y)
    {
        FVector D=Centre(Road,Y+1)-Centre(Road,Y-1);
        return FVector(D.Y,-D.X,0.).GetSafeNormal();
    }
    inline bool Junction(double Y,double Margin)
    {
        return FMath::Abs(Y+90)<Margin || FMath::Abs(Y-12)<Margin;
    }
}
