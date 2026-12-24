#include "Simulation/TheWavesTsunamiMath.h"

namespace
{
	// Ambient 4-component deep-water swell from OceanState (metres, degrees)
	constexpr double Wavelengths[4] = { 48.0, 27.0, 15.0, 8.5 };
	constexpr double Amplitudes[4] = { 0.39, 0.23, 0.13, 0.07 };
	constexpr double HeadingsDeg[4] = { 57.0, 104.0, 29.0, 144.0 };
	constexpr double Steepness[4] = { 0.72, 0.42, 0.34, 0.18 };
	constexpr double DetailFadeStart[4] = { 170.0, 135.0, 90.0, 56.0 };
	constexpr double DetailFadeEnd[4] = { 370.0, 280.0, 190.0, 125.0 };
	constexpr double Phases[4] = { 0.72, 2.6, 4.2, 1.6 };

	constexpr double OffshoreWavelengths[2] = { 108.0, 176.0 };
	constexpr double OffshoreAmplitudes[2] = { 0.38, 0.24 };
	constexpr double OffshoreHeadingsX[2] = { 0.342020, -0.573576 };
	constexpr double OffshoreHeadingsZ[2] = { 0.939693, 0.819152 };

	constexpr double Gravity = 9.81;
}

double FTheWavesTsunamiMath::SmoothStep(double Edge0, double Edge1, double X)
{
	if (FMath::IsNearlyEqual(Edge0, Edge1))
	{
		return X < Edge0 ? 0.0 : 1.0;
	}
	const double T = FMath::Clamp((X - Edge0) / (Edge1 - Edge0), 0.0, 1.0);
	return T * T * (3.0 - 2.0 * T);
}

FVector2D FTheWavesTsunamiMath::Ramp(double Distance, double Span)
{
	const double SafeSpan = FMath::Max(Span, 1e-4);
	const double U = FMath::Clamp(Distance / SafeSpan, 0.0, 1.0);
	return FVector2D(U * U * (3.0 - 2.0 * U), 6.0 * U * (1.0 - U) / SafeSpan);
}

FVector2D FTheWavesTsunamiMath::Direction(double HeadingDegrees)
{
	const double AngleRad = FMath::DegreesToRadians(HeadingDegrees);
	return FVector2D(FMath::Sin(AngleRad), FMath::Cos(AngleRad));
}

FVector2D FTheWavesTsunamiMath::RoutedPoint(const FVector2D& PointXZ, const FVector4& RiverProfile)
{
	if (RiverProfile.Z <= 0.0 || PointXZ.Y <= RiverProfile.Y || PointXZ.Y >= RiverProfile.Y + RiverProfile.Z)
	{
		return PointXZ;
	}
	const double Reach = PointXZ.Y - RiverProfile.Y;
	const double Phase = 2.0 * PI * Reach / RiverProfile.Z;
	const double S = FMath::Sin(Phase);
	const double Across = PointXZ.X - (RiverProfile.X - RiverProfile.W * S);
	const double Width = 25.0 + 10.0 * S * S;
	const double Influence = (1.0 - SmoothStep(Width - 5.0, Width + 52.0, FMath::Abs(Across)))
		* SmoothStep(0.0, 65.0, Reach)
		* (1.0 - SmoothStep(RiverProfile.Z - 63.0, RiverProfile.Z, Reach));

	const double Grade = 2.0 * PI * RiverProfile.W / RiverProfile.Z;
	const double Path = Reach + Grade * Grade * 0.25 * (Reach + RiverProfile.Z * FMath::Sin(2.0 * Phase) / (4.0 * PI));
	const double CrossGrade = 0.42 + Grade * FMath::Cos(Phase);
	const FVector2D Target(RiverProfile.X, RiverProfile.Y + Path + Across * CrossGrade);
	return FMath::Lerp(PointXZ, Target, Influence);
}

double FTheWavesTsunamiMath::SignedDistance(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params)
{
	const FVector2D Routed = RoutedPoint(PointXZ, Params.RiverProfile);
	const FVector2D Forward = Direction(Params.HeadingDegrees);
	const FVector2D Cross(Forward.Y, -Forward.X);
	const double Lateral = FVector2D::DotProduct(Cross, Routed);
	const double Bend = 16.0 * FMath::Sin(Lateral * 0.012) + 6.0 * FMath::Sin(Lateral * 0.031);
	return FVector2D::DotProduct(Forward, Routed) - Bend + Params.StartDistance - Params.Speed * (Seconds - Params.StartTime);
}

FString FTheWavesTsunamiMath::PhaseAt(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params)
{
	if (!Params.bActive || Seconds < Params.StartTime)
	{
		return TEXT("Ordinary ocean");
	}
	const double Dist = SignedDistance(PointXZ, Seconds, Params);
	const double LeadWidth = Params.Width * Params.LeadingFraction;
	const double TrailWidth = Params.Width * (1.0 - Params.LeadingFraction);

	if (Dist > LeadWidth)
	{
		return TEXT("Approach");
	}
	if (Dist > 0.0)
	{
		return TEXT("Leading rise");
	}
	const double Wake = -Dist - TrailWidth;
	if (Wake < 0.0)
	{
		return TEXT("Crest passing");
	}
	if (Wake < Params.Speed * Params.SurgeDuration)
	{
		return TEXT("Sustained surge");
	}
	if (Wake < Params.Speed * (Params.SurgeDuration + Params.RecessionDuration))
	{
		return TEXT("Recession");
	}
	return TEXT("Ordinary ocean restored");
}

FVector2D FTheWavesTsunamiMath::LocalDirection(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params)
{
	const double DX = SignedDistance(PointXZ + FVector2D(1.0, 0.0), Seconds, Params)
		- SignedDistance(PointXZ - FVector2D(1.0, 0.0), Seconds, Params);
	const double DZ = SignedDistance(PointXZ + FVector2D(0.0, 1.0), Seconds, Params)
		- SignedDistance(PointXZ - FVector2D(0.0, 1.0), Seconds, Params);
	return FVector2D(DX, DZ).GetSafeNormal();
}

FVector4 FTheWavesTsunamiMath::SampleProfile(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params)
{
	const double Age = Seconds - Params.StartTime;
	if (!Params.bActive || Age <= 0.0)
	{
		return FVector4(0.0, 0.0, 0.0, 0.0);
	}

	const double LeadWidth = Params.Width * Params.LeadingFraction;
	const double TrailWidth = Params.Width * (1.0 - Params.LeadingFraction);
	const FVector2D Forward = Direction(Params.HeadingDegrees);
	const FVector2D Cross(Forward.Y, -Forward.X);
	const double Lateral = FVector2D::DotProduct(Cross, PointXZ);

	const double Peak = Params.CrestHeight + (Params.CrestHeight - Params.SurgeHeight)
		* (0.17 * FMath::Sin(Lateral * 0.009) + 0.08 * FMath::Sin(Lateral * 0.021));
	const double PeakSlope = (Params.CrestHeight - Params.SurgeHeight)
		* (0.00153 * FMath::Cos(Lateral * 0.009) + 0.00168 * FMath::Cos(Lateral * 0.021));

	const double Bend = 16.0 * FMath::Sin(Lateral * 0.012) + 6.0 * FMath::Sin(Lateral * 0.031);
	const double Behind = Bend - FVector2D::DotProduct(Forward, PointXZ) - Params.StartDistance + Params.Speed * Age;
	const double HoldEnd = TrailWidth + Params.Speed * Params.SurgeDuration;

	double Height = 0.0;
	double Derivative = 0.0;
	double LateralDerivative = 0.0;

	if (Behind < 0.0)
	{
		// The short, steep head of a broken bore carries a fraction of
		// the rise. Vary its lead across the front while retaining the
		// original crest, onset and zero slopes at both ends. Include
		// this term in transport, floating debris and buoyancy too.
		const double U=1.+Behind/FMath::Max(.001,LeadWidth);
		const double Offset=.123+.058*FMath::Sin(.061*Lateral)+.031*FMath::Sin(.128*Lateral);
		const double OffsetSlope=.058*.061*FMath::Cos(.061*Lateral)+.031*.128*FMath::Cos(.128*Lateral);
		const FVector2D Head=Ramp(U-Offset,.132);
		const FVector2D Rise=Ramp(U,1.);
		const double Punch=.06+.16*Params.Aggression;
		const double Fill=(1.-Punch)*Rise.X+Punch*Head.X;
		Height=Peak*Fill;
		Derivative=Peak*((1.-Punch)*Rise.Y+Punch*Head.Y)/FMath::Max(.001,LeadWidth);
		LateralDerivative=PeakSlope*Fill-Punch*Peak*Head.Y*OffsetSlope;
	}
	else if (Behind < TrailWidth)
	{
		const FVector2D Shoulder = Ramp(Behind, TrailWidth);
		Height = FMath::Lerp(Peak, Params.SurgeHeight, Shoulder.X);
		Derivative = (Params.SurgeHeight - Peak) * Shoulder.Y;
		LateralDerivative = PeakSlope * (1.0 - Shoulder.X);
	}
	else
	{
		const FVector2D Fall = Ramp(Behind - HoldEnd, Params.Speed * Params.RecessionDuration);
		Height = Params.SurgeHeight * (1.0 - Fall.X);
		Derivative = -Params.SurgeHeight * Fall.Y;
	}

	const FVector2D Birth = Ramp(Age, BirthSeconds);
	const double BendSlope = 0.192 * FMath::Cos(Lateral * 0.012) + 0.186 * FMath::Cos(Lateral * 0.031);
	// Finite-depth dispersion over a moving surge. Use the same surface
	// and its derivatives for buoyancy, shading, and breaking thresholds.
	double OrbitalVelocity = 0.;
	if (Behind > -LeadWidth && Behind < TrailWidth)
	{
		const double Taper = Behind < 0 ? LeadWidth : TrailWidth;
		const double U = Behind/Taper;
		const double Env = (1.-U*U)*(1.-U*U);
		const double DEnv = -4.*U*(1.-U*U)/Taper;
		for (int32 I=0; I<3; ++I)
		{
			constexpr double K[] = {.074,.126,.198};
			constexpr double L[] = {-.036,.071,-.113};
			constexpr double A[] = {.027,.016,.008};
			const double Q = FMath::Sqrt(K[I]*K[I]+L[I]*L[I]);
			const double Omega = FMath::Sqrt(Gravity*Q*std::tanh(14.*Q));
			const double Phase = K[I]*Behind+L[I]*Lateral+(Omega-.52*K[I]*Params.Speed)*Age+I*2.14;
			const double Amp = Params.CrestHeight*A[I];
			const double Lift = Amp*FMath::Sin(Phase), Tilt = Amp*Env*FMath::Cos(Phase);
			Height += Env*Lift;
			Derivative += DEnv*Lift + K[I]*Tilt;
			LateralDerivative += L[I]*Tilt;
			OrbitalVelocity += (Omega-.52*K[I]*Params.Speed)*Tilt;
		}
	}
	const FVector2D Gradient = Birth.X * (Derivative * (BendSlope * Cross - Forward) + LateralDerivative * Cross);

	return FVector4(
		Height * Birth.X,
		Gradient.X,
		Gradient.Y,
		(Derivative * Params.Speed + OrbitalVelocity) * Birth.X + Height * Birth.Y);
}

FVector4 FTheWavesTsunamiMath::SampleTsunamiOnly(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params)
{
	const FVector2D Routed = RoutedPoint(PointXZ, Params.RiverProfile);
	FVector4 Value = SampleProfile(Routed, Seconds, Params);
	if (!Routed.Equals(PointXZ, 1e-6))
	{
		const FVector2D Across = (RoutedPoint(PointXZ + FVector2D(0.125, 0.0), Params.RiverProfile)
			- RoutedPoint(PointXZ - FVector2D(0.125, 0.0), Params.RiverProfile)) * 4.0;
		const FVector2D Along = (RoutedPoint(PointXZ + FVector2D(0.0, 0.125), Params.RiverProfile)
			- RoutedPoint(PointXZ - FVector2D(0.0, 0.125), Params.RiverProfile)) * 4.0;
		const FVector2D Gradient(Value.Y, Value.Z);
		Value.Y = FVector2D::DotProduct(Gradient, Across);
		Value.Z = FVector2D::DotProduct(Gradient, Along);
	}
	return Value;
}

FVector2D FTheWavesTsunamiMath::TransportAt(const FVector2D& PointXZ, double FrontDistance, double EventHeight, const FTheWavesTsunamiParams& Params)
{
	if (!Params.bActive || EventHeight < 0.004)
	{
		return FVector2D::ZeroVector;
	}

	const FVector2D Forward = Direction(Params.HeadingDegrees);
	const FVector2D Cross(Forward.Y, -Forward.X);
	const double Lateral = FVector2D::DotProduct(Cross, PointXZ);
	const double CrestGrade = 0.192 * FMath::Cos(Lateral * 0.012) + 0.186 * FMath::Cos(Lateral * 0.031);
	FVector2D Heading = (Forward - Cross * CrestGrade).GetSafeNormal();

	double River = 0.0;
	double CenterFlow = 1.0;
	double RestDepth = 12.0;

	if (Params.RiverProfile.Z > 0.0)
	{
		const double Reach = PointXZ.Y - Params.RiverProfile.Y;
		const double Phase = 2.0 * PI * FMath::Clamp(Reach / Params.RiverProfile.Z, 0.0, 1.0);
		const double S = FMath::Sin(Phase);
		const double Width = 25.0 + 10.0 * S * S;
		const double Across = FMath::Abs(PointXZ.X - Params.RiverProfile.X + Params.RiverProfile.W * S);
		River = (1.0 - SmoothStep(Width - 3.0, Width + 6.0, Across))
			* SmoothStep(0.0, 38.0, Reach)
			* (1.0 - SmoothStep(Params.RiverProfile.Z - 35.0, Params.RiverProfile.Z, Reach));
		const FVector2D Tangent(-2.0 * PI * Params.RiverProfile.W / Params.RiverProfile.Z * FMath::Cos(Phase), 1.0);
		Heading = FMath::Lerp(Heading, Tangent.GetSafeNormal(), River * 0.82).GetSafeNormal();
		CenterFlow = 1.0 - SmoothStep(Width * 0.36, Width, Across) * River * 0.58;
		RestDepth = FMath::Lerp(12.0, 7.5, River);
	}

	const double Elapsed = -FrontDistance / FMath::Max(Params.Speed, 0.01);
	const double TrailWidth = Params.Width * (1.0 - Params.LeadingFraction);
	const double ShoulderTime = TrailWidth / FMath::Max(Params.Speed, 0.01);
	const double HoldEnd = ShoulderTime + Params.SurgeDuration;

	double Transport = FMath::Lerp(1.0, 0.57, SmoothStep(-0.7, ShoulderTime + 3.0, Elapsed));
	Transport = FMath::Lerp(Transport, -0.30, SmoothStep(HoldEnd - 4.0, HoldEnd + 22.0, Elapsed));

	const double Velocity = 1.25 * (FMath::Sqrt(Gravity * (RestDepth + EventHeight)) - FMath::Sqrt(Gravity * RestDepth));
	FVector2D Flow = Heading * (Velocity * Transport * CenterFlow);
	// Potential flow around the nearest tower footprint. Suppress normal velocity
	// at the wall, accelerate the flanks and dissipate momentum downstream.
	const int32 Column = FMath::RoundToInt((PointXZ.X + 195.0) / 54.0);
	const int32 Row = FMath::RoundToInt((PointXZ.Y + 806.0) / 46.0);
	if (Column >= 0 && Column < 11 && Row >= 0 && Row < 4 && Row * 11 + Column < 43)
	{
		const FVector2D Offset = PointXZ - FVector2D(Column * 54 - 195, Row * 46 - 806);
		const double Distance = Offset.Size();
		const FVector2D Normal = Offset.GetSafeNormal();
		const double Weight = (1.0 - SmoothStep(16.0, 27.0, Distance))
			* FMath::Min(1.0, 144.0 / FMath::Max(1.0, Distance * Distance));
		Flow += Weight * (Flow - 2.0 * FVector2D::DotProduct(Flow, Normal) * Normal);
		Flow *= SmoothStep(9.0, 12.0, Distance);
	}
	return Flow;
}

FTheWavesWaveSample FTheWavesTsunamiMath::SampleOceanMeters(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params)
{
	FVector4 Surface(Params.SeaLevel, 0.0, 0.0, 0.0);

	const double Radius = PointXZ.Size();
	const FVector2D RadialDir = PointXZ / FMath::Max(Radius, 0.001);

	const FVector2D InletOffset = PointXZ - FVector2D(Params.ShelteredSwell.X, Params.ShelteredSwell.Y);
	const double InletRadius = InletOffset.Size();
	const double InletBlend = FMath::Clamp((InletRadius - 42.0) / 51.0, 0.0, 1.0);
	const double InletWeight = Params.ShelteredSwell.Z * (1.0 - InletBlend * InletBlend * (3.0 - 2.0 * InletBlend));
	const FVector2D InletGradient = (-6.0 * InletBlend * (1.0 - InletBlend) / 51.0 * Params.ShelteredSwell.Z)
		* (InletOffset / FMath::Max(InletRadius, 0.001));

	for (int32 i = 0; i < 4; ++i)
	{
		// Fade radii are descending. Every remaining component and
		// derivative is exactly zero outside the swell and sheltered inlet.
		if (Radius>=DetailFadeEnd[i] && InletRadius>=93.) break;
		const double AngleRad = FMath::DegreesToRadians(HeadingsDeg[i]);
		const FVector2D Dir(FMath::Cos(AngleRad), FMath::Sin(AngleRad));
		const double K = (2.0 * PI) / FMath::Max(Wavelengths[i], 0.05);
		const double Freq = FMath::Sqrt(Gravity * K);

		const double Phase = K * FVector2D::DotProduct(Dir, PointXZ) - Freq * Seconds + Phases[i];
		const double Amp = Amplitudes[i] * Params.Swell;
		const double Sine=FMath::Sin(Phase), Cosine=FMath::Cos(Phase);
		const double Shape = Sine - 0.25 * Steepness[i] * (1.-2.*Sine*Sine);
		const double Slope = Cosine * (1.+Steepness[i]*Sine);

		const double Span = DetailFadeEnd[i] - DetailFadeStart[i];
		const double Blend = FMath::Clamp((Radius - DetailFadeStart[i]) / Span, 0.0, 1.0);
		double Weight = 1.0 - Blend * Blend * (3.0 - 2.0 * Blend);
		const double WeightSlope = -6.0 * Blend * (1.0 - Blend) / Span;
		Weight += InletWeight;

		const FVector2D Gradient = Amp * (Weight * Slope * K * Dir + Shape * (WeightSlope * RadialDir + InletGradient));
		Surface.X += Amp * Weight * Shape;
		Surface.Y += Gradient.X;
		Surface.Z += Gradient.Y;
		Surface.W -= Amp * Weight * Slope * Freq;
	}

	if (Params.RiverProfile.Z > 0.0 && PointXZ.Y < Params.RiverProfile.Y)
	{
		const double Offshore = FMath::Clamp((Params.RiverProfile.Y - PointXZ.Y) / 325.0, 0.0, 1.0);
		const double Weight = Offshore * Offshore * (3.0 - 2.0 * Offshore);
		const double WeightGrad = -6.0 * Offshore * (1.0 - Offshore) / 325.0;
		for (int32 i = 0; i < 2; ++i)
		{
			const double K = (2.0 * PI) / OffshoreWavelengths[i];
			const double AngularSpeed = FMath::Sqrt(Gravity * K);
			const FVector2D Heading(OffshoreHeadingsX[i], OffshoreHeadingsZ[i]);
			const double Phase = FVector2D::DotProduct(Heading, PointXZ) * K - AngularSpeed * Seconds + i * 2.3;
			const double Amp = OffshoreAmplitudes[i] * Params.Swell;
			const double Lift = Amp * FMath::Sin(Phase);
			const double Slope = Amp * Weight * FMath::Cos(Phase);

			Surface.X += Lift * Weight;
			Surface.Y += Slope * K * Heading.X;
			Surface.Z += Slope * K * Heading.Y + Lift * WeightGrad;
			Surface.W -= Slope * AngularSpeed;
		}
	}

	const FVector4 Tsunami = SampleTsunamiOnly(PointXZ, Seconds, Params);
	Surface += Tsunami;

	FTheWavesWaveSample Result;
	Result.ElevationMeters = Surface.X;
	Result.EventHeightMeters = Tsunami.X;
	Result.GradX = Surface.Y;
	Result.GradZ = Surface.Z;
	Result.VerticalVelocity = Surface.W;
	Result.SurfaceNormalUE = FVector(-Surface.Y, -Surface.Z, 1.0).GetSafeNormal();
	Result.SignedDistanceMeters = Params.bActive ? SignedDistance(PointXZ, Seconds, Params) : Params.StartDistance;
	Result.HorizontalFlow = Params.bActive ? TransportAt(PointXZ, Result.SignedDistanceMeters, Tsunami.X, Params) : FVector2D::ZeroVector;

	const double GradMag = FMath::Sqrt(Surface.Y * Surface.Y + Surface.Z * Surface.Z);
	const double CrestProximity = Params.bActive ? (1.0 - SmoothStep(10.0, 95.0, FMath::Abs(Result.SignedDistanceMeters))) : 0.0;
	const double RiseFactor = SmoothStep(0.15, 3.8, FMath::Max(0.0, Surface.W));
	Result.CrestSteepness = FMath::Clamp(GradMag * 1.45 + CrestProximity * 0.55 + RiseFactor * 0.35, 0.0, 1.0);

	return Result;
}

FTheWavesWaveSample FTheWavesTsunamiMath::SampleOceanUE(const FVector& UEWorldPos, double Seconds, const FTheWavesTsunamiParams& Params)
{
	return SampleOceanMeters(UEToGodotXZ(UEWorldPos), Seconds, Params);
}

bool FTheWavesTsunamiMath::IsInsideDryApartmentUE(const FVector& UEWorldPos)
{
	const double GX = UEWorldPos.X * CmToMeters;
	const double GZ = UEWorldPos.Y * CmToMeters;
	const double GY = UEWorldPos.Z * CmToMeters;
	const double LocalY = GY - ApartmentFloorY;
	return FMath::Abs(GX) < ApartmentHalfWidth
		&& FMath::Abs(GZ) < ApartmentHalfWidth
		&& LocalY > -0.08
		&& LocalY < (ApartmentHeight + 0.08);
}

double FTheWavesTsunamiMath::ComputeLocalRunupMeters(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params, double ObstructionRadiusMeters)
{
	if (!Params.bActive)
	{
		return 0.0;
	}
	const FVector4 Tsunami = SampleTsunamiOnly(PointXZ, Seconds, Params);
	if (Tsunami.X < 0.1)
	{
		return 0.0;
	}
	const FVector2D Flow = TransportAt(PointXZ, SignedDistance(PointXZ, Seconds, Params), Tsunami.X, Params);
	const double FlowSpeedSq = Flow.SizeSquared();
	// Dynamic stagnation head v^2 / (2g), bounded and scaled by obstruction width
	const double StagnationHead = FMath::Clamp(FlowSpeedSq / (2.0 * Gravity), 0.0, 6.5);
	const double WidthFactor = FMath::Clamp(ObstructionRadiusMeters / 10.0, 0.25, 1.5);
	const double RiseBoost = SmoothStep(0.2, 4.5, Tsunami.W) * 1.35;
	return (StagnationHead * 0.42 + RiseBoost) * WidthFactor;
}

FVector2D FTheWavesTsunamiMath::RiverSection(double GodotZ)
{
	const double U = FMath::Clamp((GodotZ - CoastZ) / (RiverInlandZ - CoastZ), 0.0, 1.0);
	const double S = FMath::Sin(2.0 * PI * U);
	return FVector2D(-337.0 - 44.0 * S, 25.0 + 10.0 * S * S);
}
