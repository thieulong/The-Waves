#pragma once

#include "CoreMinimal.h"
#include "TheWavesTsunamiMath.generated.h"

/**
 * Shared tsunami & ocean wave parameters ported 1:1 from Godot tsunami_event.gd + ocean_state.gd.
 * All distances and elevations inside this struct are in METRES (matching Godot reference).
 *
 * Coordinate Mapping (Godot -> UE5):
 *   UE5_X = Godot_X * 100.0   (East = +X)
 *   UE5_Y = Godot_Z * 100.0   (South/Inland = +Y, Coast/Ocean = -Y at -91000 cm)
 *   UE5_Z = Godot_Y * 100.0   (Up = +Z, SeaLevel = 0 cm)
 */
USTRUCT(BlueprintType)
struct THEWAVES_API FTheWavesTsunamiParams
{
	GENERATED_BODY()

	// Tsunami profile defaults (ApartmentLayout.event_preset() for shared coastal world)
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double Aggression = .65;
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double CrestHeight = 40.0; // Apartment FLOOR (33.0) + 7.0 m

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double SurgeHeight = 33.93; // Apartment FLOOR (33.0) + 0.93 m

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double StartDistance = 2000.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double Speed = 25.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double Width = 195.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double LeadingFraction = 0.53;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double SurgeDuration = 65.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double RecessionDuration = 120.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double HeadingDegrees = 0.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	double StartTime = 0.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	bool bActive = false;

	// River bend profile: (XCenter=-282, CoastZ=-910, Length=529, BendAmp=103) in metres
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Tsunami")
	FVector4 RiverProfile = FVector4(-337.0, -910.0, 529.0, 44.0);

	// Ambient ocean state
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ocean")
	double SeaLevel = 0.0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ocean")
	double Swell = 1.0;

	// Sheltered berth swell boost at tall ship: (ShipX, ShipZ, Weight=0.48, 0)
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ocean")
	FVector4 ShelteredSwell = FVector4(-293.0, -510.0, 0.48, 0.0);

	void ResetToDefaults()
	{
		CrestHeight = 40.0;
		SurgeHeight = 33.93;
		StartDistance = 2000.0;
		Speed = 25.0;
		Width = 195.0;
		LeadingFraction = 0.53;
		SurgeDuration = 65.0;
		RecessionDuration = 120.0;
		HeadingDegrees = 0.0;
		StartTime = 0.0;
		bActive = false;
		RiverProfile = FVector4(-337.0, -910.0, 529.0, 44.0);
		SeaLevel = 0.0;
		Swell = 1.0;
		ShelteredSwell = FVector4(-293.0, -510.0, 0.48, 0.0);
	}
};

USTRUCT(BlueprintType)
struct THEWAVES_API FTheWavesWaveSample
{
	GENERATED_BODY()

	/** Total water surface elevation in metres (SeaLevel + ambient swell + tsunami). */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double ElevationMeters = 0.0;

	/** Tsunami-only elevation contribution in metres. */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double EventHeightMeters = 0.0;

	/** Surface gradient dH/dx (dimensionless, along Godot X / UE X). */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double GradX = 0.0;

	/** Surface gradient dH/dz (dimensionless, along Godot Z / UE Y). */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double GradZ = 0.0;

	/** Eulerian vertical surface velocity dH/dt in m/s. */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double VerticalVelocity = 0.0;

	/** Bounded horizontal transport velocity (vx, vz) in m/s (maps to UE X, Y). */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	FVector2D HorizontalFlow = FVector2D::ZeroVector;

	/** Unit surface normal in UE5 Z-up coordinates. */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	FVector SurfaceNormalUE = FVector::UpVector;

	/** Signed distance in metres to tsunami crest front (>0 ahead of crest, <0 behind). */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double SignedDistanceMeters = 2000.0;

	/** Normalized crest steepness / breaking foam factor [0..1]. */
	UPROPERTY(BlueprintReadOnly, Category = "Water")
	double CrestSteepness = 0.0;

	FORCEINLINE double GetElevationUECm() const { return ElevationMeters * 100.0; }
};

/**
 * Authoritative C++ port of Godot tsunami_event.gd, ocean_state.gd, coastal_layout.gd, and apartment_layout.gd.
 * All functions are pure and thread-safe for ParallelFor ocean mesh updates.
 */
class THEWAVES_API FTheWavesTsunamiMath
{
public:
	static constexpr double MetersToCm = 100.0;
	static constexpr double CmToMeters = 0.01;
	static constexpr double BirthSeconds = 3.0;

	// Shared CoastalLayout constants (metres)
	static constexpr double HighwayX = 18.0;
	static constexpr double RoadHeight = 2.65;
	static constexpr double HighwayStart = -351.0;
	static constexpr double HighwayEnd = 452.0;
	static constexpr double HighwayWidth = 22.0;
	static constexpr double GroundY = 1.75;
	static constexpr double StreetY = 1.87;
	static constexpr double CoastZ = -910.0;
	static constexpr double RiverInlandZ = -381.0;

	// ApartmentLayout constants (metres)
	static constexpr double ApartmentFloorY = 33.0;
	static constexpr double ApartmentHeight = 3.0;
	static constexpr double ApartmentHalfWidth = 3.0;

	// Rooftop constants (metres)
	static constexpr double RooftopDeckY = 33.89;
	static constexpr double RooftopSiteX = 127.0;
	static constexpr double RooftopSiteZ = 105.0;
	static constexpr double RooftopHalfSizeX = 8.2;
	static constexpr double RooftopHalfSizeZ = 10.0;

	// Tall Ship constants (metres)
	static constexpr double ShipCenterX = -293.0;
	static constexpr double ShipCenterZ = -510.0;
	static constexpr double ShipYawRad = -0.27;
	static constexpr double ShipFreeboard = 4.63;

	// Coordinate conversion helpers
	static FORCEINLINE FVector GodotMetersToUE(const FVector& GodotXYZ)
	{
		return FVector(GodotXYZ.X * MetersToCm, GodotXYZ.Z * MetersToCm, GodotXYZ.Y * MetersToCm);
	}

	static FORCEINLINE FVector2D UEToGodotXZ(const FVector& UEWorldPos)
	{
		return FVector2D(UEWorldPos.X * CmToMeters, UEWorldPos.Y * CmToMeters);
	}

	static FORCEINLINE double UEToGodotY(double UEWorldZ)
	{
		return UEWorldZ * CmToMeters;
	}

	static FORCEINLINE double GodotYToUE(double GodotY)
	{
		return GodotY * MetersToCm;
	}

	static double SmoothStep(double Edge0, double Edge1, double X);
	static FVector2D Ramp(double Distance, double Span);

	/** Sinusoidal river-bend routing matching TsunamiEvent.routed_point(). */
	static FVector2D RoutedPoint(const FVector2D& PointXZ, const FVector4& RiverProfile);

	/** Tsunami propagation direction in Godot XZ plane. */
	static FVector2D Direction(double HeadingDegrees);

	/** Signed distance in metres ahead of the breaking crest. */
	static double SignedDistance(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params);

	/** Human-readable tsunami phase string matching TsunamiEvent.phase_at(). */
	static FString PhaseAt(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params);

	/** Local wave propagation direction accounting for river-bend routing. */
	static FVector2D LocalDirection(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params);

	/** Tsunami-only profile sample: (height, dH/dx, dH/dz, dH/dt) in metres. */
	static FVector4 SampleTsunamiOnly(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params);

	/** Bounded horizontal transport velocity (m/s) matching TsunamiEvent.transport_at(). */
	static FVector2D TransportAt(const FVector2D& PointXZ, double FrontDistance, double EventHeight, const FTheWavesTsunamiParams& Params);

	/** Full ocean + tsunami sample at Godot XZ coordinates (metres). */
	static FTheWavesWaveSample SampleOceanMeters(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params);

	/** Full ocean + tsunami sample at UE5 world coordinates (centimetres). */
	static FTheWavesWaveSample SampleOceanUE(const FVector& UEWorldPos, double Seconds, const FTheWavesTsunamiParams& Params);

	/** Dry-room exclusion test for the Apartment interior (UE5 cm coordinates). */
	static bool IsInsideDryApartmentUE(const FVector& UEWorldPos);

	/** Local run-up elevation boost against buildings or vessel hull (metres). */
	static double ComputeLocalRunupMeters(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params, double ObstructionRadiusMeters = 8.0);

	/** River channel center X and half-width (metres) at given Godot Z. */
	static FVector2D RiverSection(double GodotZ);

private:
	static FVector4 SampleProfile(const FVector2D& PointXZ, double Seconds, const FTheWavesTsunamiParams& Params);
};
