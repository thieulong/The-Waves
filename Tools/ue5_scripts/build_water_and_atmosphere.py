"""
build_water_and_atmosphere.py
UE 5.9 Editor Python script for M14 — The Waves Photorealistic Reconstruction.

Creates and saves:
  - /Game/Water/MPC_TheWavesWater       (Material Parameter Collection)
  - /Game/Water/M_TheWaves_Ocean        (Single Layer Water + Beer-Lambert + Lacy Foam + Multi-Octave Normals)
  - /Game/Water/M_TheWaves_ApartmentGlass (Wet rain streaks + droplet refraction + Beer-Lambert submerged glass + boiling meniscus)
  - /Game/Water/M_TheWaves_ShipDeckWash (Turbulent directional foam & wet sheen washing across oak planks)
  - /Game/VFX/M_TheWaves_RainSheet      (3-layer wind-sheared rain streaks & storm mist)
  - /Game/VFX/M_TheWaves_BreakingSpray  (Depth-faded volumetric-feeling backlit emerald-silver spray billows)
  - /Game/VFX/NS_TheWaves_Rain          (Niagara System asset for rain, when Niagara templates are available)
  - /Game/VFX/NS_TheWaves_BreakingSpray (Niagara System asset for breaking-crest spray)

Run via:
  export UE_LocalDataCachePath=/Volumes/SSD-250GB/UnrealDDC
  export UE_SharedDataCachePath=/Volumes/SSD-250GB/UnrealDDC
  /Volumes/SSD-250GB/UnrealEngine/UE_5.9/Engine/Binaries/Mac/UnrealEditor-Cmd \
      "$PWD"/TheWaves.uproject \
      -ExecutePythonScript="$PWD"/Tools/ue5_scripts/build_water_and_atmosphere.py \
      -unattended -nop4 -nosplash -NullRHI
"""

import unreal

MEL = unreal.MaterialEditingLibrary
EAL = unreal.EditorAssetLibrary
ASSET_TOOLS = unreal.AssetToolsHelpers.get_asset_tools()


def log(msg: str) -> None:
    unreal.log(f"[TheWaves][Water] {msg}")


def ensure_dir(package_dir: str) -> None:
    if not EAL.does_directory_exist(package_dir):
        EAL.make_directory(package_dir)


def create_or_replace_asset(asset_name: str, package_path: str, asset_class, factory):
    ensure_dir(package_path)
    full_path = f"{package_path}/{asset_name}"
    if EAL.does_asset_exist(full_path):
        existing = EAL.load_asset(full_path)
        if existing is not None:
            if isinstance(existing, unreal.Material):
                MEL.delete_all_material_expressions(existing)
            return existing
        EAL.delete_asset(full_path)
    asset = ASSET_TOOLS.create_asset(asset_name, package_path, asset_class, factory)
    if asset is None:
        raise RuntimeError(f"Failed to create asset {full_path}")
    return asset


def save_asset(asset_path: str) -> None:
    ok = EAL.save_asset(asset_path, only_if_is_dirty=False)
    if not ok:
        raise RuntimeError(f"Failed to save asset {asset_path}")
    log(f"Saved {asset_path}")


def make_mpc_param(mat, mpc, param_name: str, x: int, y: int):
    node = MEL.create_material_expression(mat, unreal.MaterialExpressionCollectionParameter, x, y)
    node.set_editor_property("collection", mpc)
    node.set_editor_property("parameter_name", param_name)
    return node


def make_const(mat, val: float, x: int, y: int):
    node = MEL.create_material_expression(mat, unreal.MaterialExpressionConstant, x, y)
    node.set_editor_property("r", float(val))
    return node


def make_const3(mat, r: float, g: float, b: float, x: int, y: int):
    node = MEL.create_material_expression(mat, unreal.MaterialExpressionConstant3Vector, x, y)
    node.set_editor_property("constant", unreal.LinearColor(float(r), float(g), float(b), 1.0))
    return node


def make_mask(mat, src_node, r=False, g=False, b=False, a=False, x=0, y=0):
    mask = MEL.create_material_expression(mat, unreal.MaterialExpressionComponentMask, x, y)
    mask.set_editor_property("r", bool(r))
    mask.set_editor_property("g", bool(g))
    mask.set_editor_property("b", bool(b))
    mask.set_editor_property("a", bool(a))
    MEL.connect_material_expressions(src_node, "", mask, "")
    return mask


def make_custom(mat, desc: str, code: str, input_names: list, output_type, x: int, y: int):
    node = MEL.create_material_expression(mat, unreal.MaterialExpressionCustom, x, y)
    node.set_editor_property("description", desc)
    node.set_editor_property("output_type", output_type)
    node.set_editor_property("code", code)
    custom_inputs = []
    for name in input_names:
        ci = unreal.CustomInput()
        ci.set_editor_property("input_name", name)
        custom_inputs.append(ci)
    node.set_editor_property("inputs", custom_inputs)
    return node


def set_translucency_lighting_mode(mat, preferred_names: list) -> None:
    enum_cls = unreal.TranslucencyLightingMode
    for name in preferred_names:
        if hasattr(enum_cls, name):
            mat.set_editor_property("translucency_lighting_mode", getattr(enum_cls, name))
            return


# =============================================================================
# 1. Material Parameter Collection: /Game/Water/MPC_TheWavesWater
# =============================================================================
def build_mpc():
    mpc = create_or_replace_asset(
        "MPC_TheWavesWater",
        "/Game/Water",
        unreal.MaterialParameterCollection,
        unreal.MaterialParameterCollectionFactoryNew(),
    )

    scalars = [
        ("Time", 0.0),
        ("WaveElevation", 0.0),       # World-space cm at hero apartment glass
        ("CrestX", -120000.0),        # Advancing wave crest coordinate (cm)
        ("Wetness", 0.0),             # 0..1 global rain/surge wetness (0.0 = dry matte asphalt in Clear/Windy before wave)
        ("Turbidity", 0.35),          # 0..1 urban sediment turbidity
        ("SubmersionDepth", 0.0),     # Observer submersion depth (cm)
        ("WindStrength", 0.62),       # 0..1 wind speed
        ("RainIntensity", 0.45),      # 0..1 rain intensity
        ("StormDarkening", 0.18),     # 0..1 storm darkening factor
        ("LightningFlash", 0.0),      # 0..1 instantaneous lightning intensity
        ("DeckWash", 0.0),            # 0..1.25 tall ship deck wash intensity
        ("FlowSpeed", 0.0),           # m/s local surge flow speed
        ("DaylightFactor", 0.18),     # 0..1 daylight factor (0.18 = moody dusk)
        ("WindowFloorZ", 3308.0),     # Apartment window sill Z (cm)
    ]
    # Keep IDs, since material collection nodes store them in their cooked shaders.
    existing_scalars = {str(p.get_editor_property("parameter_name")): p
                        for p in mpc.get_editor_property("scalar_parameters")}
    scalar_structs = []
    for name, val in scalars:
        p = existing_scalars.get(name, unreal.CollectionScalarParameter())
        p.set_editor_property("parameter_name", name)
        p.set_editor_property("default_value", float(val))
        scalar_structs.append(p)
    mpc.set_editor_property("scalar_parameters", scalar_structs)

    vectors = [
        ("SunDirection", (-0.82, -0.45, 0.14, 1.0)),
        ("WaveDirection", (0.0, 1.0, 0.0, 0.0)),
        ("DryRoomMin", (-500.0, -500.0, 3250.0, 0.0)),
        ("DryRoomMax", (500.0, 500.0, 3650.0, 0.0)),
    ]
    existing_vectors = {str(p.get_editor_property("parameter_name")): p
                        for p in mpc.get_editor_property("vector_parameters")}
    vec_structs = []
    for name, rgba in vectors:
        v = existing_vectors.get(name, unreal.CollectionVectorParameter())
        v.set_editor_property("parameter_name", name)
        v.set_editor_property("default_value", unreal.LinearColor(*rgba))
        vec_structs.append(v)
    mpc.set_editor_property("vector_parameters", vec_structs)

    save_asset("/Game/Water/MPC_TheWavesWater")
    return mpc


# =============================================================================
# 2. Master Ocean Material: /Game/Water/M_TheWaves_Ocean
# =============================================================================
OCEAN_GERSTNER_WPO_HLSL = """
// Multi-cascade GPU rolling Gerstner swells in world cm (Z-up)
// Gives the entire ocean body fluid, organic rolling motion at full GPU framerate.
float2 p = WorldPos.xy * 0.01; // world meters
float distApt = length(p);
// Strict dry-apartment safety: zero WPO within 16m of Apartment interior
float aptSafe = smoothstep(7.5, 19.0, distApt);
float distCam = length(WorldPos - CamPos) * 0.01;
float farFade = 1.0 - smoothstep(950.0, 2200.0, distCam);

float t = Time;
float wind = lerp(0.75, 1.35, saturate(WindStrength));
float surgeBoost = 1.0 + saturate(FlowSpeed * 0.08) * 0.55;
// Leave the hull contact patch at the CPU wave height, including the
// mooring excursion. Surface normal detail continues across the patch.
float hullFade = smoothstep(28.0, 55.0, length(p-float2(-293.,-510.)));
float ampScale = aptSafe * hullFade * farFade * wind * surgeBoost;

float2 wDir = normalize(WaveDir.xy + float2(0.0001, 0.0));
float2 wCross = float2(-wDir.y, wDir.x);

// 4 directional Gerstner cascades aligned with swell + cross-chop
float2 dirs[4] = {
    normalize(wDir * 0.92 + wCross * 0.39),
    normalize(wDir * 0.84 - wCross * 0.54),
    normalize(wDir * 0.55 + wCross * 0.83),
    normalize(wDir * 0.42 - wCross * 0.91)
};
float wavelengths[4] = { 36.0, 20.0, 11.5, 6.4 };
float amplitudes[4]  = { 0.42, 0.26, 0.14, 0.075 };
float steepness[4]   = { 0.48, 0.44, 0.38, 0.30 };

float3 dispM = float3(0.0, 0.0, 0.0);
for (int i = 0; i < 4; i++)
{
    float k = 6.2831853 / wavelengths[i];
    float c = sqrt(9.81 / k);
    float f = k * dot(dirs[i], p) - c * k * t;
    float a = amplitudes[i] * ampScale;
    float q = steepness[i];
    float s = sin(f);
    float co = cos(f);
    dispM.x += dirs[i].x * (q * a * co);
    dispM.y += dirs[i].y * (q * a * co);
    dispM.z += a * s;
}

return dispM * 100.0; // convert meters -> UE cm
"""

OCEAN_NORMAL_HLSL = """
// Multi-octave animated capillary & wind-sheared ripples in world meters (Z-up)
float2 p = WorldPos.xy * 0.01;
float dist = length(WorldPos - CamPos) * 0.01;
float rippleFade = 1.0 - smoothstep(35.0, 220.0, dist);
float closeFade  = 1.0 - smoothstep(15.0, 90.0, dist);
float t = Time;
float wind = saturate(WindStrength);
float foamMask = saturate(VertexFoam);

float2 g = float2(0.0, 0.0);

// 6 directional capillary / gravity-ripple octaves with cross-wave phase modulation
float2 dirs[6] = {
    float2(0.80,  0.60),
    float2(0.14,  0.99),
    float2(-0.67, 0.74),
    float2(0.95, -0.31),
    float2(-0.34,-0.94),
    float2(0.52, -0.85)
};
float scales[6] = { 1.35, 2.40, 4.30, 7.60, 13.5, 22.0 };
float speeds[6] = { 2.40, 3.30, 4.60, 6.10, 8.20, 10.5 };
float amps[6]   = { 0.24, 0.18, 0.13, 0.085, 0.055, 0.032 };

for (int i = 0; i < 6; i++)
{
    float2 d = dirs[i];
    float2 ac = float2(-d.y, d.x);
    float sc = scales[i];
    float ph = dot(p, d) * sc - t * speeds[i]
        + 1.15 * sin(dot(p, ac) * sc * 0.26 + t * (0.75 + 0.13 * i))
        + 0.62 * sin(dot(p, d + ac * 0.37) * sc * 0.33 - t * (0.48 + 0.11 * i));
    float fade = (i >= 4) ? closeFade : rippleFade;
    g += d * cos(ph) * amps[i] * fade;
}

float strength = lerp(0.28, 0.66, wind) * 1.42 * (1.0 - foamMask * 0.48);
float3 n = normalize(float3(-g.x * strength, -g.y * strength, 1.0));
return n;
"""

OCEAN_COLOR_FOAM_HLSL = """
// Domain-warped churning sea-foam with flowing UV advection + deep storm slate-navy pelagic water
// Returns float4(BaseColor.rgb, FinalFoamMask)
float2 p = WorldPos.xy * 0.01;
float dist = length(WorldPos - CamPos) * 0.01;
float detailFade = 1.0 - smoothstep(65.0, 340.0, dist);
float t = Time;
float storm = saturate(StormDarkening);
float dayLift = lerp(0.78, 1.45, saturate(DaylightFactor));

float2 waveDir = normalize(WaveDir.xy + float2(0.0001, 0.0));
float2 across = float2(-waveDir.y, waveDir.x);

// Flowing UV advection: churns forward along surge flow & cascades down the vertical breaking face
float flowAdvect = t * (0.68 + saturate(FlowSpeed * 0.08) * 0.85);
float2 uv = float2(
    dot(p, across) * 0.30,
    dot(p, waveDir) * 0.20 - WorldPos.z * 0.0046 - flowAdvect
);

// Hash + bilinear value noise helper via sin-dot (fast, artifact-free in UE HLSL)
#define TW_HASH(q) frac(sin(dot(q, float2(127.1, 311.7))) * 43758.5453123)
float2 c0 = floor(uv * 0.52 + float2(3.1, 7.4));
float2 f0 = frac(uv * 0.52 + float2(3.1, 7.4));
f0 = f0 * f0 * (3.0 - 2.0 * f0);
float wx = lerp(lerp(TW_HASH(c0), TW_HASH(c0 + float2(1,0)), f0.x),
                lerp(TW_HASH(c0 + float2(0,1)), TW_HASH(c0 + float2(1,1)), f0.x), f0.y);

float2 c1 = floor(uv * 0.52 + float2(19.7, 2.3) - float2(0.0, t * 0.25));
float2 f1 = frac(uv * 0.52 + float2(19.7, 2.3) - float2(0.0, t * 0.25));
f1 = f1 * f1 * (3.0 - 2.0 * f1);
float wy = lerp(lerp(TW_HASH(c1), TW_HASH(c1 + float2(1,0)), f1.x),
                lerp(TW_HASH(c1 + float2(0,1)), TW_HASH(c1 + float2(1,1)), f1.x), f1.y);

float2 warp = float2(wx, wy) - 0.5;
float2 wp = uv + warp * 0.88;

// Coarse billowing foam + ridged mid-web + fine wind-sheared whitewater streaks
float2 cc = floor(wp * 1.05);
float2 fc = frac(wp * 1.05);
fc = fc * fc * (3.0 - 2.0 * fc);
float coarse = lerp(lerp(TW_HASH(cc), TW_HASH(cc + float2(1,0)), fc.x),
                    lerp(TW_HASH(cc + float2(0,1)), TW_HASH(cc + float2(1,1)), fc.x), fc.y);

float2 cm = floor(wp * 4.0 - warp * 1.85 + float2(coarse * 1.25, -coarse * 0.95));
float2 fm = frac(wp * 4.0 - warp * 1.85 + float2(coarse * 1.25, -coarse * 0.95));
fm = fm * fm * (3.0 - 2.0 * fm);
float midN = lerp(lerp(TW_HASH(cm), TW_HASH(cm + float2(1,0)), fm.x),
                  lerp(TW_HASH(cm + float2(0,1)), TW_HASH(cm + float2(1,1)), fm.x), fm.y);
float web = smoothstep(.22,.84,midN);

// Elongated streaky whitewater pouring down the breaking face & across streets
float2 ct = floor(float2(wp.x * 10.5 + web * 1.5, wp.y * 3.8 - coarse * 1.3));
float2 ft = frac(float2(wp.x * 10.5 + web * 1.5, wp.y * 3.8 - coarse * 1.3));
ft = ft * ft * (3.0 - 2.0 * ft);
float threadN = lerp(lerp(TW_HASH(ct), TW_HASH(ct + float2(1,0)), ft.x),
                     lerp(TW_HASH(ct + float2(0,1)), TW_HASH(ct + float2(1,1)), ft.x), ft.y);
float thread = smoothstep(.26,.86,threadN);

float2 cf = floor(wp * 21.0 + float2(thread * 2.4, -web * 2.1));
float2 ff = frac(wp * 21.0 + float2(thread * 2.4, -web * 2.1));
ff = ff * ff * (3.0 - 2.0 * ff);
float micro = lerp(lerp(TW_HASH(cf), TW_HASH(cf + float2(1,0)), ff.x),
                   lerp(TW_HASH(cf + float2(0,1)), TW_HASH(cf + float2(1,1)), ff.x), ff.y);

float lace = saturate(coarse * 0.45 + web * 0.58);
float crisp = saturate(thread * 0.68 + micro * 0.45);
lace = lerp(lace, lace * (0.50 + 0.80 * crisp) + crisp * 0.30, detailFade);

// VertexColor channels: R=foam/crest, G=crest_translucency, B=urban_turbidity, VAlpha=wet_runup
float vFoam = saturate(VCol.r);
float vCrest = saturate(VCol.g);
float vTurb = saturate(max(VCol.b, GlobalTurbidity * 0.55));
float vRunup = saturate(VAlpha);

// High-contrast lacy whitewater foam: 75-80% deep dark storm ocean, whitewater strictly on top breaking lip & lacy streaks
float lacyVeins = smoothstep(0.62, 0.86, web * 0.62 + thread * 0.58);
float lipOnly = smoothstep(0.82, 0.98, vFoam) * smoothstep(0.35, 0.85, vCrest);
float crestCap = lipOnly * smoothstep(0.42, 0.78, lace);
float faceStreaks = smoothstep(0.36, 0.88, vFoam) * smoothstep(0.64, 0.88, thread * 0.72 + web * 0.40) * 0.78;
float runupFoam = smoothstep(0.48, 0.90, vRunup) * smoothstep(0.62, 0.86, lace * 0.72 + web * 0.45) * 0.70;
float groups = smoothstep(0.33, 0.74, coarse);
float finalFoam = saturate(max(crestCap * (0.45 + 0.45 * groups),
                            max(faceStreaks * groups * 0.48, runupFoam * 0.7)));

// Deep menacing dark storm-ocean slate-navy troughs -> backlit emerald-teal upper curl -> dark silty urban floodwater
float3 pelagicDeep  = float3(0.006, 0.018, 0.032) * dayLift;
float3 aeratedTeal  = float3(0.018, 0.049, 0.061) * dayLift;
float3 siltyUrban   = float3(0.012, 0.028, 0.032) * dayLift;

float3 waterBase = lerp(pelagicDeep, aeratedTeal, pow(vCrest, 1.35) * 0.72 + vRunup * 0.16);
waterBase = lerp(waterBase, siltyUrban, vTurb * 0.58);
waterBase *= (1.0 - storm * 0.20);

// Crisp storm-lit lacy whitewater foam (contrasting sharply against dark storm-navy water)
float3 foamTint = lerp(float3(0.70, 0.78, 0.83), float3(0.94, 0.97, 0.99), smoothstep(0.40, 0.85, lacyVeins + lipOnly * 0.35));
foamTint *= lerp(0.88, 1.12, saturate(DaylightFactor)) * (1.0 - storm * 0.12);

// Break continuous foam contours into drifting patches of entrained air.
float broken = smoothstep(0.19, 0.76, midN * 0.52 + threadN * 0.28 + coarse * 0.2);
// Slow, metre-scale cells separate breaking sections even at long range.
float2 patches = float2(dot(p, across)*0.026, dot(p,waveDir)*0.054 - Time*0.36)
               + warp*0.23 + WorldPos.z*float2(0.00009,-0.00038);
float2 cell = floor(patches);
float2 q = frac(patches);
q *= q*(3.0-2.0*q);
float bank = lerp(lerp(TW_HASH(cell), TW_HASH(cell+float2(1,0)),q.x),
                  lerp(TW_HASH(cell+float2(0,1)),TW_HASH(cell+float2(1,1)),q.x),q.y);
float torn = smoothstep(0.34,0.81,bank*0.65+coarse*0.23+web*0.12);
float cap = lipOnly * smoothstep(0.32,0.83,broken*0.60+lace*0.4);
finalFoam = saturate((0.16 + 0.84*torn) * (finalFoam*(0.22+0.58*broken) + cap*0.64)
                     + runupFoam*0.21);
// Broken aerated sheets, with softer trailing water and sparse spray.
float churn = .43*midN+.32*threadN+.25*micro;
float froth = smoothstep(.35,.76,churn+.22*(bank-.5));
float spindrift = smoothstep(.40,.83,coarse)*smoothstep(.44,.87,threadN);
float lip = smoothstep(.46,.91,vCrest)*smoothstep(.48,.91,vFoam);
finalFoam = saturate(finalFoam*.32 + lip*(.06+.57*froth+.23*spindrift)*(.34+.74*torn)
    + vRunup*.17*froth + smoothstep(.48,.86,vFoam)*spindrift*.23);
// Fine air entrainment on the rising face, stretched by the advancing front.
float ribbons = smoothstep(.47,.84,threadN*.65+coarse*.35)*smoothstep(.31,.77,bank);
float bubble = smoothstep(.42,.87,micro)*detailFade;
finalFoam = saturate(finalFoam*(.81+.26*bubble)+ribbons*vFoam*(.19+.23*bubble));
float streak = smoothstep(.45,.82,midN*.57+threadN*.43);
finalFoam = saturate(finalFoam*(.79+.32*streak) + lip*streak*.13);
// Vertical advection across the steep bore face. Blend two scales of
// backwash so foam doesn't hang in static columns at a grid boundary.
float2 down = float2(dot(p,across)*.14, WorldPos.z*.002 + Time*.77) + warp*.25;
float2 tile = floor(down);
float2 uvDrop = smoothstep(0.,1.,frac(down));
float plume = lerp(lerp(TW_HASH(tile),TW_HASH(tile+float2(1,0)),uvDrop.x),
                   lerp(TW_HASH(tile+float2(0,1)),TW_HASH(tile+float2(1,1)),uvDrop.x),uvDrop.y);
float wash=smoothstep(.36,.84,plume*.53+threadN*.26+midN*.21);
float fringe=smoothstep(.24,.68,vFoam+.15*(plume-.5))*smoothstep(.16,.71,vCrest);
finalFoam=saturate(finalFoam*.76 + fringe*(.08+.56*wash+.21*froth) + vRunup*wash*.27);
waterBase+=float3(.002,.033,.038)*dayLift*wash*vCrest;
// Thin draining sheets and air pockets. Rotate the fine octave relative
// to the world grid and fade subpixel lace before the distant skyline.
float2 sheet = float2(dot(p,across)*.72, dot(p,waveDir)*.46 + WorldPos.z*.0038 + Time*.93)
             + warp*.94 + float2(threadN,midN)*.32;
float2 swirled = float2(.8*sheet.x-.6*sheet.y,.6*sheet.x+.8*sheet.y);
float2 sc = floor(swirled);
float2 sf = smoothstep(0.,1.,frac(swirled));
float pockets = lerp(lerp(TW_HASH(sc),TW_HASH(sc+float2(1,0)),sf.x),
                     lerp(TW_HASH(sc+float2(0,1)),TW_HASH(sc+float2(1,1)),sf.x),sf.y);
float film = 1.-smoothstep(.016,.095,abs(pockets*.68+.32*micro-.51));
float fleece = smoothstep(.32,.83,.4*pockets+.44*micro+.16*threadN);
float aeration = saturate(fringe + vRunup*.84 + lip*.32);
float nearFoam = aeration*detailFade;
finalFoam = saturate(finalFoam*(1.-.45*nearFoam*(1.-fleece)) +
                     nearFoam*(.19*film+.24*fleece) + vRunup*.16*streak);
waterBase = lerp(waterBase, float3(.013,.105,.113)*dayLift, .46*aeration*(1.-wash));
// Reserve whitewater for the overturning rim and local impacts.
float rim = smoothstep(.59,.94,vCrest);
finalFoam *= saturate(.055+rim*(.48+.51*broken)+.25*smoothstep(.77,.99,vRunup));
waterBase = lerp(waterBase,float3(.025,.032,.024)*dayLift,.72*vTurb);
waterBase *= .63+.37*rim;
float3 baseCol = lerp(waterBase, foamTint, finalFoam);
return float4(baseCol, finalFoam);
"""

OCEAN_SSS_EMISSIVE_HLSL = """
// Glowing backlit emerald-teal subsurface translucency on thin upper curl + restrained dusk foam edge lift
float vCrest = saturate(VCol.g);
float vFoam  = saturate(VCol.r);
float vTurb  = saturate(max(VCol.b, GlobalTurbidity * 0.42));
float foam   = saturate(FoamMask);
float storm  = saturate(StormDarkening);

float3 viewDir = normalize(CamPos - WorldPos);
float3 sunDir  = normalize(SunDir.xyz + float3(0.0001, 0.0, 0.0));
float3 waveBack = normalize(float3(-WaveDir.x, -WaveDir.y, 0.24));

float backSun = pow(saturate(dot(-viewDir, sunDir)), 2.0);
float backHor = pow(saturate(dot(-viewDir, waveBack)), 1.6);
float fresnel = pow(1.0 - saturate(abs(viewDir.z)), 3.4);

float thickness = lerp(5.2, 0.65, vCrest);
float3 beer = exp(-thickness * float3(0.54, 0.12, 0.088));

float sssWeight = .49*pow(vCrest, 2.2) * (1.0 - fresnel * 0.48) * (1.0 - foam * 0.85) * (1.0 - vTurb * 0.45);
float lightDrive = (0.34 + 0.76 * backHor + 0.66 * backSun * lerp(0.48, 1.15, saturate(DaylightFactor)))
    * (1.0 - storm * 0.16) + LightningFlash * 1.50;

// Luminous backlit emerald-teal glow through the thin curling upper wave lip
float3 emeraldTint = lerp(float3(0.016, 0.115, 0.112), float3(0.052, 0.275, 0.250), vCrest) * (0.60 + 0.65 * beer);
emeraldTint = lerp(emeraldTint, float3(0.12, 0.38, 0.42), saturate(LightningFlash * 0.65));
float3 sssGlow = emeraldTint * sssWeight * lightDrive * 0.82;

// Restrained sky-scattered highlight ONLY on crisp top breaking lip foam (never washes wave into snowbank)
float lipPop = smoothstep(0.72, 0.95, vFoam) * pow(foam, 1.22);
float3 foamEmissive = float3(0.16, 0.21, 0.23) * lipPop * (0.68 + 0.42 * saturate(DaylightFactor) + LightningFlash * 0.85);

return sssGlow * 0.35 + foamEmissive * 1.3;
"""

OCEAN_SLW_ABSORPTION_HLSL = """
// Beer-Lambert RGB absorption coefficients (1/m): dark storm pelagic -> turbid silty urban floodwater
float turb = saturate(max(VCol.b, GlobalTurbidity * 0.65));
float3 clearAbs  = float3(0.58, 0.18, 0.12);
float3 turbidAbs = float3(0.95, 0.62, 0.56);
return lerp(clearAbs, turbidAbs, turb);
"""

OCEAN_SLW_SCATTER_HLSL = """
// Single-Layer Water volumetric in-scattering coefficients (menacing dark Pacific storm slate-teal)
float turb = saturate(max(VCol.b, GlobalTurbidity * 0.65));
float crest = saturate(VCol.g);
float3 clearScat  = lerp(float3(0.008, 0.022, 0.030), float3(0.014, 0.032, 0.042), crest);
float3 turbidScat = float3(0.018, 0.034, 0.036);
return lerp(clearScat, turbidScat, turb);
"""


def build_ocean_material(mpc):
    mat = create_or_replace_asset(
        "M_TheWaves_Ocean",
        "/Game/Water",
        unreal.Material,
        unreal.MaterialFactoryNew(),
    )
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_OPAQUE)
    mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_SINGLE_LAYER_WATER)
    mat.set_editor_property("two_sided", True)

    world_pos = MEL.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -1100, -400)
    cam_pos = MEL.create_material_expression(mat, unreal.MaterialExpressionCameraPositionWS, -1100, -250)
    vcol = MEL.create_material_expression(mat, unreal.MaterialExpressionVertexColor, -1100, -50)

    p_time = make_mpc_param(mat, mpc, "Time", -1100, 120)
    p_wind = make_mpc_param(mat, mpc, "WindStrength", -1100, 220)
    p_turb = make_mpc_param(mat, mpc, "Turbidity", -1100, 320)
    p_storm = make_mpc_param(mat, mpc, "StormDarkening", -1100, 420)
    p_day = make_mpc_param(mat, mpc, "DaylightFactor", -1100, 520)
    p_light = make_mpc_param(mat, mpc, "LightningFlash", -1100, 620)
    p_sun = make_mpc_param(mat, mpc, "SunDirection", -1100, 720)
    p_wdir = make_mpc_param(mat, mpc, "WaveDirection", -1100, 820)
    p_flow = make_mpc_param(mat, mpc, "FlowSpeed", -1100, 920)

    vcol_r = make_mask(mat, vcol, r=True, x=-860, y=-80)

    # 1) Color & churning lacy foam custom node with flowing UV advection
    col_foam = make_custom(
        mat,
        "OceanColorAndLacyFoam",
        OCEAN_COLOR_FOAM_HLSL,
        ["WorldPos", "CamPos", "Time", "VCol", "VAlpha", "GlobalTurbidity", "StormDarkening", "DaylightFactor", "WaveDir", "FlowSpeed"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT4,
        -520,
        -220,
    )
    MEL.connect_material_expressions(world_pos, "", col_foam, "WorldPos")
    MEL.connect_material_expressions(cam_pos, "", col_foam, "CamPos")
    MEL.connect_material_expressions(p_time, "", col_foam, "Time")
    MEL.connect_material_expressions(vcol, "", col_foam, "VCol")
    MEL.connect_material_expressions(vcol, "A", col_foam, "VAlpha")
    MEL.connect_material_expressions(p_turb, "", col_foam, "GlobalTurbidity")
    MEL.connect_material_expressions(p_storm, "", col_foam, "StormDarkening")
    MEL.connect_material_expressions(p_day, "", col_foam, "DaylightFactor")
    MEL.connect_material_expressions(p_wdir, "", col_foam, "WaveDir")
    MEL.connect_material_expressions(p_flow, "", col_foam, "FlowSpeed")

    base_rgb = make_mask(mat, col_foam, r=True, g=True, b=True, x=-240, y=-260)
    foam_a = make_mask(mat, col_foam, a=True, x=-240, y=-140)
    MEL.connect_material_property(base_rgb, "", unreal.MaterialProperty.MP_BASE_COLOR)

    # Roughness: 0.045 glassy water -> 0.68 aerated foam
    rough_lerp = MEL.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -40, -140)
    rough_lerp.set_editor_property("const_a", 0.045)
    rough_lerp.set_editor_property("const_b", 0.68)
    MEL.connect_material_expressions(foam_a, "", rough_lerp, "Alpha")
    MEL.connect_material_property(rough_lerp, "", unreal.MaterialProperty.MP_ROUGHNESS)

    # Specular: 0.58 water -> 0.16 foam
    spec_lerp = MEL.create_material_expression(mat, unreal.MaterialExpressionLinearInterpolate, -40, -10)
    spec_lerp.set_editor_property("const_a", 0.58)
    spec_lerp.set_editor_property("const_b", 0.16)
    MEL.connect_material_expressions(foam_a, "", spec_lerp, "Alpha")
    MEL.connect_material_property(spec_lerp, "", unreal.MaterialProperty.MP_SPECULAR)

    # Metallic: 0.0
    c_zero = make_const(mat, 0.0, -40, 110)
    MEL.connect_material_property(c_zero, "", unreal.MaterialProperty.MP_METALLIC)

    # 2) Multi-octave animated capillary normals
    norm_node = make_custom(
        mat,
        "OceanCapillaryNormals",
        OCEAN_NORMAL_HLSL,
        ["WorldPos", "CamPos", "Time", "WindStrength", "VertexFoam"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT3,
        -520,
        180,
    )
    MEL.connect_material_expressions(world_pos, "", norm_node, "WorldPos")
    MEL.connect_material_expressions(cam_pos, "", norm_node, "CamPos")
    MEL.connect_material_expressions(p_time, "", norm_node, "Time")
    MEL.connect_material_expressions(p_wind, "", norm_node, "WindStrength")
    MEL.connect_material_expressions(vcol_r, "", norm_node, "VertexFoam")
    MEL.connect_material_property(norm_node, "", unreal.MaterialProperty.MP_NORMAL)

    # 3) Backlit emerald-teal crest translucency (Emissive)
    sss_node = make_custom(
        mat,
        "OceanCrestEmeraldSSS",
        OCEAN_SSS_EMISSIVE_HLSL,
        ["WorldPos", "CamPos", "VCol", "GlobalTurbidity", "FoamMask", "StormDarkening", "DaylightFactor", "LightningFlash", "SunDir", "WaveDir"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT3,
        -520,
        420,
    )
    MEL.connect_material_expressions(world_pos, "", sss_node, "WorldPos")
    MEL.connect_material_expressions(cam_pos, "", sss_node, "CamPos")
    MEL.connect_material_expressions(vcol, "", sss_node, "VCol")
    MEL.connect_material_expressions(p_turb, "", sss_node, "GlobalTurbidity")
    MEL.connect_material_expressions(foam_a, "", sss_node, "FoamMask")
    MEL.connect_material_expressions(p_storm, "", sss_node, "StormDarkening")
    MEL.connect_material_expressions(p_day, "", sss_node, "DaylightFactor")
    MEL.connect_material_expressions(p_light, "", sss_node, "LightningFlash")
    MEL.connect_material_expressions(p_sun, "", sss_node, "SunDir")
    MEL.connect_material_expressions(p_wdir, "", sss_node, "WaveDir")
    MEL.connect_material_property(sss_node, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    # 3B) GPU World Position Offset (WPO) multi-cascade rolling Gerstner swells
    world_pos_wpo = MEL.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -860, 660)
    if hasattr(unreal, "WorldPositionIncludedOffsets") and hasattr(unreal.WorldPositionIncludedOffsets, "WPT_EXCLUDE_ALL_SHADER_OFFSETS"):
        world_pos_wpo.set_editor_property(
            "world_position_shader_offset",
            unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS,
        )
    wpo_node = make_custom(
        mat,
        "OceanGerstnerWPO",
        OCEAN_GERSTNER_WPO_HLSL,
        ["WorldPos", "CamPos", "Time", "WindStrength", "FlowSpeed", "WaveDir"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT3,
        -520,
        660,
    )
    MEL.connect_material_expressions(world_pos_wpo, "", wpo_node, "WorldPos")
    MEL.connect_material_expressions(cam_pos, "", wpo_node, "CamPos")
    MEL.connect_material_expressions(p_time, "", wpo_node, "Time")
    MEL.connect_material_expressions(p_wind, "", wpo_node, "WindStrength")
    MEL.connect_material_expressions(p_flow, "", wpo_node, "FlowSpeed")
    MEL.connect_material_expressions(p_wdir, "", wpo_node, "WaveDir")
    MEL.connect_material_property(wpo_node, "", unreal.MaterialProperty.MP_WORLD_POSITION_OFFSET)

    # 4) Single Layer Water output node (Beer-Lambert absorption & scattering)
    if hasattr(unreal, "MaterialExpressionSingleLayerWaterMaterialOutput"):
        slw_out = MEL.create_material_expression(
            mat, unreal.MaterialExpressionSingleLayerWaterMaterialOutput, 180, 380
        )
        abs_node = make_custom(
            mat,
            "SLW_BeerLambertAbsorption",
            OCEAN_SLW_ABSORPTION_HLSL,
            ["VCol", "GlobalTurbidity"],
            unreal.CustomMaterialOutputType.CMOT_FLOAT3,
            -160,
            340,
        )
        MEL.connect_material_expressions(vcol, "", abs_node, "VCol")
        MEL.connect_material_expressions(p_turb, "", abs_node, "GlobalTurbidity")

        scat_node = make_custom(
            mat,
            "SLW_Scattering",
            OCEAN_SLW_SCATTER_HLSL,
            ["VCol", "GlobalTurbidity"],
            unreal.CustomMaterialOutputType.CMOT_FLOAT3,
            -160,
            480,
        )
        MEL.connect_material_expressions(vcol, "", scat_node, "VCol")
        MEL.connect_material_expressions(p_turb, "", scat_node, "GlobalTurbidity")

        phase_g = make_const(mat, 0.35, -80, 600)
        behind_scale = make_const3(mat, 0.85, 0.96, 0.94, -80, 680)

        MEL.connect_material_expressions(scat_node, "", slw_out, "ScatteringCoefficients")
        MEL.connect_material_expressions(abs_node, "", slw_out, "AbsorptionCoefficients")
        MEL.connect_material_expressions(phase_g, "", slw_out, "PhaseG")
        MEL.connect_material_expressions(behind_scale, "", slw_out, "ColorScaleBehindWater")

    MEL.recompile_material(mat)
    save_asset("/Game/Water/M_TheWaves_Ocean")
    return mat


# =============================================================================
# 3. Apartment Wet/Submerged Glass: /Game/Water/M_TheWaves_ApartmentGlass
# =============================================================================
GLASS_MAIN_HLSL = """
// Returns float4(BaseColor.rgb, Opacity)
// Mirrors apartment_glass.gdshader: wet rain streaks + Beer-Lambert submerged murky teal + boiling meniscus + rising micro-bubbles
float waveDepthM = (WaveElevation - WorldPos.z) * 0.01;
float submersion = smoothstep(-0.035, 0.10, waveDepthM);
float t = Time;
float rain = saturate(RainIntensity * 1.15 + Wetness * 0.15);
float flowDrive = 0.65 + FlowSpeed * 0.18;

float2 p = float2(UV.x * 6.0, WorldPos.z * 0.01);
float heightFrac = saturate((WorldPos.z - WindowFloorZ) / 284.0);

#define TW_GHASH(q) frac(sin(dot(q, float2(127.1, 311.7))) * 43758.5453123)

// Value noise helper inline
float2 sc = floor(float2(p.x * 1.65 - t * (0.28 * flowDrive + 0.22), p.y * 2.15 - t * 0.42));
float2 sf = frac(float2(p.x * 1.65 - t * (0.28 * flowDrive + 0.22), p.y * 2.15 - t * 0.42));
sf = sf * sf * (3.0 - 2.0 * sf);
float siltTurb = lerp(lerp(TW_GHASH(sc), TW_GHASH(sc + float2(1,0)), sf.x),
                      lerp(TW_GHASH(sc + float2(0,1)), TW_GHASH(sc + float2(1,1)), sf.x), sf.y);

// Beer-Lambert submerged urban floodwater
float opticalPath = max(waveDepthM, 0.0) * 1.15;
float3 beerExt = float3(1.52, 0.72, 0.66) + siltTurb * float3(0.45, 0.38, 0.32);
float3 beerTrans = exp(-beerExt * opticalPath);
float absorption = 1.0 - saturate(dot(beerTrans, float3(0.28, 0.44, 0.28)));

float3 shallowEmerald = float3(0.068, 0.265, 0.260);
float3 siltyMid       = float3(0.038, 0.155, 0.158);
float3 deepCore       = float3(0.018, 0.082, 0.090);
float3 waterBody = lerp(shallowEmerald, siltyMid, smoothstep(0.18, 0.82, siltTurb) * 0.58 + absorption * 0.42);
float3 subTint   = lerp(waterBody, deepCore, saturate(absorption * 0.78));

// Turbulent submerged caustic filaments
float meander = sin(p.y * 2.6 + p.x * 1.54) * 4.3 + cos(p.y * 4.1 - p.x * 2.3) * 2.4;
float scrawl = sin(p.x * 13.0 + p.y * 19.0 - t * 4.6 + meander)
    * sin(p.x * 7.7 - p.y * 24.0 + t * 3.5 - meander * 0.50);
float caustics = pow(max(scrawl * 0.6 + 0.4, 0.0), 2.6) * submersion * exp(-max(waveDepthM, 0.0) * 0.90);
subTint += caustics * float3(0.14, 0.30, 0.27);

// Boiling 3-layer waterline meniscus
float along = p.x * 11.2 - t * flowDrive;
float menWave = sin(along * 0.79 + t * 2.3) * 0.055
    + cos(along * 1.93 - t * 4.1) * 0.022
    + sin(along * 3.7 + t * 6.2) * 0.010;
float roughLine = waveDepthM + menWave;

float menBand  = 1.0 - smoothstep(0.042, 0.36, abs(roughLine));
float menLip   = 1.0 - smoothstep(0.010, 0.075, abs(roughLine - 0.018));
float menCrest = 1.0 - smoothstep(0.006, 0.040, abs(roughLine + 0.004));
float underLip = (1.0 - smoothstep(0.014, 0.14, abs(roughLine + 0.058))) * submersion;
subTint *= (1.0 - underLip * 0.42);

float foamLace = 0.65 + 0.35 * sin(p.x * 46.0 + p.y * 29.0 + t * 3.5) * sin(p.x * 27.0 - p.y * 36.0);
float foam = saturate(menBand * foamLace * 0.92 + menLip * 0.88 + menCrest * 0.80);

// Rising suspended micro-bubbles below waterline (2 scales)
float2 bDrift = float2(sin(p.y * 8.2 + p.x * 3.0 + t * 1.65), cos(p.x * 4.2 + p.y * 3.4 - t * 2.15)) * 0.45;
float2 b1 = float2(p.x * 12.0 - t * 0.45, (p.y - t * 0.52) * 10.0) + bDrift;
float2 b1Cell = floor(b1);
float b1Seed = TW_GHASH(b1Cell);
float2 b1Cen = float2(0.24 + 0.50 * b1Seed, 0.19 + 0.61 * TW_GHASH(b1Cell + 19.4));
float b1Dist = length((frac(b1) - b1Cen) * float2(1.0, 0.78));
float b1Rad = 0.04 + 0.135 * b1Seed * b1Seed;
float bubbles1 = (1.0 - smoothstep(b1Rad * 0.28, b1Rad + 0.015, b1Dist)) * step(0.46, b1Seed);

float2 b2 = float2(p.x * 28.0 - t * 0.85, (p.y - t * 0.80) * 24.0) + bDrift * 1.8;
float2 b2Cell = floor(b2);
float b2Seed = TW_GHASH(b2Cell + 7.1);
float2 b2Cen = float2(0.24 + 0.50 * b2Seed, 0.19 + 0.61 * TW_GHASH(b2Cell + 31.7));
float b2Dist = length((frac(b2) - b2Cen) * float2(1.0, 0.78));
float b2Rad = 0.04 + 0.12 * b2Seed * b2Seed;
float bubbles2 = (1.0 - smoothstep(b2Rad * 0.28, b2Rad + 0.018, b2Dist)) * step(0.50, b2Seed);

float bubbles = max(bubbles1, bubbles2 * 0.65) * submersion * exp(-max(waveDepthM, 0.0) * 0.72) * 0.82;

// Above-waterline animated downward rain streaks & bead heads
float wobble = sin(p.y * 6.5 + UV.x * 42.0) * 0.16;
float hCol = floor(UV.x * 78.0 + wobble * 0.22);
float hSeed = TW_GHASH(float2(hCol, 3.7));
float hX = frac(UV.x * 78.0 + wobble * 0.22);
float hSpeed = 0.22 + hSeed * 0.42;
float hPhase = frac(p.y * (0.78 + 1.55 * hSeed) + t * hSpeed + hSeed * 5.3);
float hWob = (hSeed - 0.5) * 0.55 + sin(p.y * 9.0 + hSeed * 18.0) * 0.08;
float hDx = abs(hX - (0.5 + hWob));
float hActive = step(0.46, hSeed);
float hTrail = (1.0 - smoothstep(0.018, 0.068, hDx)) * (1.0-smoothstep(0.0,0.51,frac(hPhase+0.06))) * hActive;
float hHead  = (1.0 - smoothstep(0.015, 0.082, length(float2(hDx * 1.4, (hPhase - 0.94) * 5.5)))) * hActive;

float rainStreak = (hTrail * 0.65 + hHead * 1.15) * rain * (1.0 - submersion);
float sillMist = (1.0 - smoothstep(0.0, 0.22, heightFrac)) * 0.30 * (1.0 - submersion);

float bright = saturate(max(foam, bubbles * 0.92) + rainStreak * 0.42);
float3 dryGlaze = lerp(float3(0.36, 0.44, 0.48), float3(0.58, 0.64, 0.66), sillMist);
float3 glaze = lerp(dryGlaze, subTint, submersion);
float3 highlightCol = float3(0.88, 0.95, 0.95) * (1.0 - StormDarkening * 0.12);
float3 finalCol = lerp(glaze, highlightCol, bright);

float baseAlpha = lerp(0.016 + sillMist * 0.034 + rainStreak * 0.085, lerp(0.95, 0.992, absorption), submersion);
float finalAlpha = saturate(min(0.995, baseAlpha + bright * 0.18));

return float4(finalCol, finalAlpha);
"""

GLASS_NORMAL_HLSL = """
// Analytical raindrop bead + meniscus ripple normal for refraction & wet specular
float waveDepthM = (WaveElevation - WorldPos.z) * 0.01;
float submersion = smoothstep(-0.035, 0.10, waveDepthM);
float t = Time;
float rain = saturate(RainIntensity * 1.15 + Wetness * 0.15);
float2 p = float2(UV.x * 6.0, WorldPos.z * 0.01);

#define TW_NHASH(q) frac(sin(dot(q, float2(127.1, 311.7))) * 43758.5453123)

float wobble = sin(p.y * 6.5 + UV.x * 42.0) * 0.16;
float hCol = floor(UV.x * 78.0 + wobble * 0.22);
float hSeed = TW_NHASH(float2(hCol, 3.7));
float hX = frac(UV.x * 78.0 + wobble * 0.22);
float hSpeed = 0.22 + hSeed * 0.42;
float hPhase = frac(p.y * (0.78 + 1.55 * hSeed) + t * hSpeed + hSeed * 5.3);
float hWob = (hSeed - 0.5) * 0.55 + sin(p.y * 9.0 + hSeed * 18.0) * 0.08;
float sdx = hX - (0.5 + hWob);
float hActive = step(0.46, hSeed);

float2 headVec = float2(sdx * 1.4, (hPhase - 0.94) * 5.5);
float headDist = length(headVec);
float headMask = (1.0 - smoothstep(0.015, 0.085, headDist)) * hActive * rain * (1.0 - submersion);
float2 dropN = (headVec / max(headDist, 0.001)) * headMask * 0.45;

// Submerged turbulent wave normal
float2 subN = float2(
    sin(p.y * 14.0 + t * 3.8),
    cos(p.x * 11.0 - t * 3.1)
) * 0.22 * submersion;

float2 nxy = dropN + subN;
return normalize(float3(nxy.x, nxy.y, 1.0));
"""


def build_apartment_glass_material(mpc):
    mat = create_or_replace_asset(
        "M_TheWaves_ApartmentGlass",
        "/Game/Water",
        unreal.Material,
        unreal.MaterialFactoryNew(),
    )
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    set_translucency_lighting_mode(
        mat,
        ["TLM_SURFACE_PER_PIXEL_LIGHTING", "TLM_SURFACE", "TLM_VOLUMETRIC_DIRECTIONAL"],
    )
    mat.set_editor_property("two_sided", True)

    world_pos = MEL.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -1000, -300)
    uv_node = MEL.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -1000, -180)

    p_time = make_mpc_param(mat, mpc, "Time", -1000, -40)
    p_welev = make_mpc_param(mat, mpc, "WaveElevation", -1000, 60)
    p_rain = make_mpc_param(mat, mpc, "RainIntensity", -1000, 160)
    p_wet = make_mpc_param(mat, mpc, "Wetness", -1000, 260)
    p_flow = make_mpc_param(mat, mpc, "FlowSpeed", -1000, 360)
    p_storm = make_mpc_param(mat, mpc, "StormDarkening", -1000, 460)
    p_wfloor = make_mpc_param(mat, mpc, "WindowFloorZ", -1000, 560)

    main_node = make_custom(
        mat,
        "ApartmentGlassWetAndSubmerged",
        GLASS_MAIN_HLSL,
        ["WorldPos", "UV", "Time", "WaveElevation", "RainIntensity", "Wetness", "FlowSpeed", "StormDarkening", "WindowFloorZ"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT4,
        -480,
        -120,
    )
    MEL.connect_material_expressions(world_pos, "", main_node, "WorldPos")
    MEL.connect_material_expressions(uv_node, "", main_node, "UV")
    MEL.connect_material_expressions(p_time, "", main_node, "Time")
    MEL.connect_material_expressions(p_welev, "", main_node, "WaveElevation")
    MEL.connect_material_expressions(p_rain, "", main_node, "RainIntensity")
    MEL.connect_material_expressions(p_wet, "", main_node, "Wetness")
    MEL.connect_material_expressions(p_flow, "", main_node, "FlowSpeed")
    MEL.connect_material_expressions(p_storm, "", main_node, "StormDarkening")
    MEL.connect_material_expressions(p_wfloor, "", main_node, "WindowFloorZ")

    base_rgb = make_mask(mat, main_node, r=True, g=True, b=True, x=-180, y=-180)
    opacity_a = make_mask(mat, main_node, a=True, x=-180, y=-60)
    MEL.connect_material_property(base_rgb, "", unreal.MaterialProperty.MP_BASE_COLOR)
    MEL.connect_material_property(opacity_a, "", unreal.MaterialProperty.MP_OPACITY)

    # Rich emissive lift so murky teal Beer-Lambert floodwater, boiling meniscus & bubbles read unmistakably at dusk
    emissive_mul = MEL.create_material_expression(mat, unreal.MaterialExpressionMultiply, 20, -180)
    emissive_mul.set_editor_property("const_b", 0.68)
    MEL.connect_material_expressions(base_rgb, "", emissive_mul, "A")
    MEL.connect_material_property(emissive_mul, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    # Glossy wet glass roughness & specular
    c_rough = make_const(mat, 0.05, 20, -20)
    c_spec = make_const(mat, 0.85, 20, 60)
    c_refract = make_const(mat, 1.04, 20, 140)
    MEL.connect_material_property(c_rough, "", unreal.MaterialProperty.MP_ROUGHNESS)
    MEL.connect_material_property(c_spec, "", unreal.MaterialProperty.MP_SPECULAR)
    MEL.connect_material_property(c_refract, "", unreal.MaterialProperty.MP_REFRACTION)

    # Analytical droplet & submerged ripple normal
    norm_node = make_custom(
        mat,
        "ApartmentGlassNormal",
        GLASS_NORMAL_HLSL,
        ["WorldPos", "UV", "Time", "WaveElevation", "RainIntensity", "Wetness"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT3,
        -480,
        240,
    )
    MEL.connect_material_expressions(world_pos, "", norm_node, "WorldPos")
    MEL.connect_material_expressions(uv_node, "", norm_node, "UV")
    MEL.connect_material_expressions(p_time, "", norm_node, "Time")
    MEL.connect_material_expressions(p_welev, "", norm_node, "WaveElevation")
    MEL.connect_material_expressions(p_rain, "", norm_node, "RainIntensity")
    MEL.connect_material_expressions(p_wet, "", norm_node, "Wetness")
    MEL.connect_material_property(norm_node, "", unreal.MaterialProperty.MP_NORMAL)

    MEL.recompile_material(mat)
    save_asset("/Game/Water/M_TheWaves_ApartmentGlass")
    return mat


# =============================================================================
# 4. Tall Ship Deck Wash Material: /Game/Water/M_TheWaves_ShipDeckWash
# =============================================================================
SHIP_WASH_HLSL = """
// Returns float4(BaseColor.rgb, Opacity)
// Mirrors ship_film.gdshader: turbulent directional foam & wet sheen washing across oak planks
float wash = clamp(DeckWash, 0.0, 1.25);
float t = Time;
// Map UV (0..1) to ship deck coordinates: x in [-7, +7] m across beam, y in [-20, +16] m along hull
float2 deck = float2((UV.x - 0.5) * 14.0, (UV.y - 0.5) * 36.0);
float latSign = (deck.x >= 0.0) ? 1.0 : -1.0;

float2 inflow = normalize(float2(-latSign, 0.35));
float2 across = float2(-inflow.y, inflow.x);
float2 moving = deck - inflow * t * (1.25 + wash * 0.65);

#define TW_SHASH(q) frac(sin(dot(q, float2(127.1, 311.7))) * 43758.5453123)

float2 c0 = floor(moving * 0.55 + float2(2.3, 6.1));
float2 f0 = frac(moving * 0.55 + float2(2.3, 6.1));
f0 = f0 * f0 * (3.0 - 2.0 * f0);
float wx = lerp(lerp(TW_SHASH(c0), TW_SHASH(c0 + float2(1,0)), f0.x),
                lerp(TW_SHASH(c0 + float2(0,1)), TW_SHASH(c0 + float2(1,1)), f0.x), f0.y);

float2 c1 = floor(moving * 0.55 + float2(14.7, 9.2));
float2 f1 = frac(moving * 0.55 + float2(14.7, 9.2));
f1 = f1 * f1 * (3.0 - 2.0 * f1);
float wy = lerp(lerp(TW_SHASH(c1), TW_SHASH(c1 + float2(1,0)), f1.x),
                lerp(TW_SHASH(c1 + float2(0,1)), TW_SHASH(c1 + float2(1,1)), f1.x), f1.y);
float2 warp = float2(wx, wy) - 0.5;

float2 cs = floor(moving * float2(0.75, 0.52) + warp * 0.85);
float2 fs = frac(moving * float2(0.75, 0.52) + warp * 0.85);
fs = fs * fs * (3.0 - 2.0 * fs);
float sheetN = lerp(lerp(TW_SHASH(cs), TW_SHASH(cs + float2(1,0)), fs.x),
                    lerp(TW_SHASH(cs + float2(0,1)), TW_SHASH(cs + float2(1,1)), fs.x), fs.y);
float patches = smoothstep(0.12, 0.88, 0.34 + sheetN * 0.86);

float tongueShift = (sheetN - 0.5) * 1.45;
float limit = 6.52 - wash * (1.85 + patches * 1.15) + tongueShift;
float extent = smoothstep(limit, limit + 0.56, abs(deck.x));
float tips = smoothstep(-18.8, -13.6, deck.y) * (1.0 - smoothstep(10.8, 15.6, deck.y));

// Ridged seafoam web ribbons
float2 ruv = float2(dot(moving, inflow) * 1.35, dot(moving, across) * 3.10) + warp * 1.35;
float2 cr = floor(ruv * 1.55);
float2 fr = frac(ruv * 1.55);
fr = fr * fr * (3.0 - 2.0 * fr);
float rA = 1.0 - abs(lerp(lerp(TW_SHASH(cr), TW_SHASH(cr + float2(1,0)), fr.x),
                          lerp(TW_SHASH(cr + float2(0,1)), TW_SHASH(cr + float2(1,1)), fr.x), fr.y) * 2.0 - 1.0);
float foamRibbons = smoothstep(0.69, 0.95, rA*rA) * smoothstep(0.24,0.79,wx);

// Leading-edge froth lip
float leadEdge = smoothstep(limit - 0.08, limit + 0.24, abs(deck.x))
    * (1.0 - smoothstep(limit + 0.24, limit + 0.74, abs(deck.x)));
float gunwaleChurn = smoothstep(5.4, 6.9, abs(deck.x)) * 0.45;
float foam = saturate(foamRibbons * 0.60 + leadEdge * patches * 0.45 + gunwaleChurn * 0.55);

float depthProxy = saturate(extent * patches * wash);
float3 waterBody = lerp(float3(0.026, 0.072, 0.076), float3(0.010, 0.036, 0.042), depthProxy);
float3 foamCol   = float3(0.84, 0.90, 0.88) * (1.0 - StormDarkening * 0.16);
float3 color = lerp(waterBody, foamCol, foam);

float alpha = saturate(extent * tips * patches * wash * (0.19 + foam * 0.49));
return float4(color, alpha);
"""

SHIP_WASH_NORMAL_HLSL = """
float t = Time;
float2 deck = float2((UV.x - 0.5) * 14.0, (UV.y - 0.5) * 36.0);
float gx = cos(deck.x * 4.2 + deck.y * 1.9 - t * 6.4) * 0.28
    - sin(deck.x * 8.6 - deck.y * 5.2 + t * 8.1) * 0.18;
float gy = cos(deck.x * 4.2 + deck.y * 1.9 - t * 6.4) * 0.14
    + sin(deck.x * 8.6 - deck.y * 5.2 + t * 8.1) * 0.14;
return normalize(float3(-gx * 0.25, -gy * 0.25, 1.0));
"""


def build_ship_deck_wash_material(mpc):
    mat = create_or_replace_asset(
        "M_TheWaves_ShipDeckWash",
        "/Game/Water",
        unreal.Material,
        unreal.MaterialFactoryNew(),
    )
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    set_translucency_lighting_mode(
        mat,
        ["TLM_SURFACE_PER_PIXEL_LIGHTING", "TLM_SURFACE", "TLM_VOLUMETRIC_DIRECTIONAL"],
    )
    mat.set_editor_property("two_sided", True)

    uv_node = MEL.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -850, -140)
    p_time = make_mpc_param(mat, mpc, "Time", -850, -20)
    p_wash = make_mpc_param(mat, mpc, "DeckWash", -850, 80)
    p_storm = make_mpc_param(mat, mpc, "StormDarkening", -850, 180)

    wash_node = make_custom(
        mat,
        "ShipDeckWashFoam",
        SHIP_WASH_HLSL,
        ["UV", "Time", "DeckWash", "StormDarkening"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT4,
        -460,
        -80,
    )
    MEL.connect_material_expressions(uv_node, "", wash_node, "UV")
    MEL.connect_material_expressions(p_time, "", wash_node, "Time")
    MEL.connect_material_expressions(p_wash, "", wash_node, "DeckWash")
    MEL.connect_material_expressions(p_storm, "", wash_node, "StormDarkening")

    rgb = make_mask(mat, wash_node, r=True, g=True, b=True, x=-160, y=-120)
    alpha = make_mask(mat, wash_node, a=True, x=-160, y=0)
    MEL.connect_material_property(rgb, "", unreal.MaterialProperty.MP_BASE_COLOR)
    MEL.connect_material_property(alpha, "", unreal.MaterialProperty.MP_OPACITY)

    emissive = MEL.create_material_expression(mat, unreal.MaterialExpressionMultiply, 40, -120)
    emissive.set_editor_property("const_b", 0.14)
    MEL.connect_material_expressions(rgb, "", emissive, "A")
    MEL.connect_material_property(emissive, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)

    c_rough = make_const(mat, 0.12, 40, 20)
    c_spec = make_const(mat, 0.72, 40, 100)
    MEL.connect_material_property(c_rough, "", unreal.MaterialProperty.MP_ROUGHNESS)
    MEL.connect_material_property(c_spec, "", unreal.MaterialProperty.MP_SPECULAR)

    norm_node = make_custom(
        mat,
        "ShipDeckWashNormal",
        SHIP_WASH_NORMAL_HLSL,
        ["UV", "Time"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT3,
        -460,
        200,
    )
    MEL.connect_material_expressions(uv_node, "", norm_node, "UV")
    MEL.connect_material_expressions(p_time, "", norm_node, "Time")
    MEL.connect_material_property(norm_node, "", unreal.MaterialProperty.MP_NORMAL)

    MEL.recompile_material(mat)
    save_asset("/Game/Water/M_TheWaves_ShipDeckWash")
    return mat


# =============================================================================
# 5. VFX Materials: /Game/VFX/M_TheWaves_RainSheet & M_TheWaves_BreakingSpray
# =============================================================================
RAIN_SHEET_HLSL = """
// Returns float4(EmissiveColor.rgb, Opacity)
// Mirrors evening_rain.gdshader: 3-layer wind-sheared rain streaks + storm mist
float storm = saturate(StormDarkening);
float wind = saturate(WindStrength);
float rain = saturate(RainIntensity);
float t = Time;

float effWind = wind + storm * 0.45;
float effRain = clamp(rain * (1.0 + storm * 0.55), 0.0, 1.4);
float fallSpd = 1.0 + storm * 0.48 + wind * 0.25;

float2 p = UV;
p.x -= p.y * (0.05 + effWind * 0.30);

float streaks = 0.0;
float2 grids[3]  = { float2(92.0, 17.0), float2(151.0, 26.0), float2(58.0, 11.0) };
float speeds[3]  = { 1.12, 0.84, 1.48 };
float weights[3] = { 0.34, 0.22, 0.24 };

for (int i = 0; i < 3; i++)
{
    float2 q = p + float2(-t * (0.02 + effWind * 0.04) * (1.0 + 0.3 * i), -t * speeds[i] * fallSpd);
    float2 gp = q * grids[i];
    float2 cell = floor(gp);
    float2 uv = frac(gp) - float2(0.5, 0.41);
    float seed = frac(sin(dot(cell, float2(39.321, 71.37))) * 13758.546);
    float strand = 1.0 - smoothstep(0.008, 0.072, abs(uv.x - (seed - 0.5) * 0.66));
    float layer = strand * smoothstep(-0.40, -0.09, uv.y) * (1.0 - smoothstep(0.0, 0.35, uv.y))
        * step(0.72 - effRain * 0.42, seed) * (0.48 + 0.52 * sin(seed * 3.1 + i * 1.2));
    streaks += layer * weights[i];
}

float sideMask = 1.0 - smoothstep(0.25, 0.55, abs(WorldNormal.z));
float vertFade = smoothstep(0.0, 0.12, UV.y) * smoothstep(0.0, 0.12, 1.0 - UV.y);
float alpha = saturate((streaks * effRain + storm * 0.03 * rain) * 0.49 * sideMask * vertFade);
float3 duskTint = lerp(float3(0.68, 0.78, 0.86), float3(0.56, 0.66, 0.74), storm);
float3 dayTint  = lerp(float3(0.86, 0.91, 0.96), float3(0.70, 0.78, 0.84), storm);
float3 col = lerp(duskTint, dayTint, saturate(DaylightFactor));
col = lerp(col, float3(0.92, 0.96, 1.0), saturate(LightningFlash * 0.65));

return float4(col, alpha);
"""

BREAKING_SPRAY_HLSL = """
// Returns float4(SprayColor.rgb, Opacity)
// Dense, luminous, billowing sea-spray & tsunami mist plumes (Opacity 0.55-0.75) — ZERO hard card edges!
float2 c = UV - 0.5;
float radial = 1.0 - smoothstep(0.08, 0.48, length(c * float2(1.0, 1.08)));
float edgeFade = smoothstep(0.01, 0.16, UV.x) * smoothstep(0.01, 0.16, 1.0 - UV.x)
    * smoothstep(0.01, 0.18, UV.y) * smoothstep(0.01, 0.20, 1.0 - UV.y);
float t = Time;

#define TW_BHASH(q) frac(sin(dot(q, float2(127.1, 311.7))) * 43758.5453123)

// 3-octave billowing turbulent mist cloud
float2 sw = UV * 2.8 + float2(WorldPos.x * 0.00024, -t * 0.52);
float2 c0 = floor(sw);
float2 f0 = frac(sw);
f0 = f0 * f0 * (3.0 - 2.0 * f0);
float n0 = lerp(lerp(TW_BHASH(c0), TW_BHASH(c0 + float2(1,0)), f0.x),
                lerp(TW_BHASH(c0 + float2(0,1)), TW_BHASH(c0 + float2(1,1)), f0.x), f0.y);

float2 sw2 = sw * 2.15 + float2(n0 * 1.45, -t * 0.44);
float2 c1 = floor(sw2);
float2 f1 = frac(sw2);
f1 = f1 * f1 * (3.0 - 2.0 * f1);
float n1 = lerp(lerp(TW_BHASH(c1), TW_BHASH(c1 + float2(1,0)), f1.x),
                lerp(TW_BHASH(c1 + float2(0,1)), TW_BHASH(c1 + float2(1,1)), f1.x), f1.y);

float2 sw3 = sw2 * 2.10 + float2(-n1 * 1.15, -t * 0.62);
float2 c2 = floor(sw3);
float2 f2 = frac(sw3);
f2 = f2 * f2 * (3.0 - 2.0 * f2);
float n2 = lerp(lerp(TW_BHASH(c2), TW_BHASH(c2 + float2(1,0)), f2.x),
                lerp(TW_BHASH(c2 + float2(0,1)), TW_BHASH(c2 + float2(1,1)), f2.x), f2.y);

float density = n0 * 0.48 + n1 * 0.34 + n2 * 0.18;
// Airy, wispy, translucent sea-mist clouds (never solid opaque white walls!)
float mask = smoothstep(0.21, 0.76, density * (0.48 + 0.62 * radial)) * radial * edgeFade;

float topLit = saturate(1.0 - UV.y);
float dayLift = lerp(0.80, 1.15, saturate(DaylightFactor));
float3 shadowTeal  = float3(0.56, 0.70, 0.75) * dayLift;
float3 midMist     = float3(0.78, 0.87, 0.90) * dayLift;
float3 silverCrown = float3(0.92, 0.96, 0.98) * dayLift;

float3 col = lerp(shadowTeal, midMist, saturate(topLit * 0.65 + density * 0.42));
col = lerp(col, silverCrown, saturate(topLit * 0.55 + (1.0 - radial) * 0.28));
col *= (1.0 - saturate(StormDarkening) * 0.10);
col += float3(0.28, 0.38, 0.46) * saturate(LightningFlash) * 0.65;

// Translucent billowing mist plumes (0.28-0.42 peak opacity so dark wave face stays clearly visible behind spray)
float alpha = saturate(mask*.87)*lerp(.44,1.,saturate(DaylightFactor));
col*=lerp(.34,1.,saturate(DaylightFactor));
return float4(col, alpha);
"""


def build_rain_sheet_material(mpc):
    mat = create_or_replace_asset(
        "M_TheWaves_RainSheet",
        "/Game/VFX",
        unreal.Material,
        unreal.MaterialFactoryNew(),
    )
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
    mat.set_editor_property("two_sided", True)

    uv_node = MEL.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -820, -240)
    wnorm_node = MEL.create_material_expression(mat, unreal.MaterialExpressionVertexNormalWS, -820, -120)
    p_time = make_mpc_param(mat, mpc, "Time", -820, -20)
    p_rain = make_mpc_param(mat, mpc, "RainIntensity", -820, 80)
    p_wind = make_mpc_param(mat, mpc, "WindStrength", -820, 180)
    p_storm = make_mpc_param(mat, mpc, "StormDarkening", -820, 280)
    p_day = make_mpc_param(mat, mpc, "DaylightFactor", -820, 380)
    p_light = make_mpc_param(mat, mpc, "LightningFlash", -820, 480)

    rain_node = make_custom(
        mat,
        "RainSheetStreaks",
        RAIN_SHEET_HLSL,
        ["UV", "WorldNormal", "Time", "RainIntensity", "WindStrength", "StormDarkening", "DaylightFactor", "LightningFlash"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT4,
        -440,
        60,
    )
    MEL.connect_material_expressions(uv_node, "", rain_node, "UV")
    MEL.connect_material_expressions(wnorm_node, "", rain_node, "WorldNormal")
    MEL.connect_material_expressions(p_time, "", rain_node, "Time")
    MEL.connect_material_expressions(p_rain, "", rain_node, "RainIntensity")
    MEL.connect_material_expressions(p_wind, "", rain_node, "WindStrength")
    MEL.connect_material_expressions(p_storm, "", rain_node, "StormDarkening")
    MEL.connect_material_expressions(p_day, "", rain_node, "DaylightFactor")
    MEL.connect_material_expressions(p_light, "", rain_node, "LightningFlash")

    rgb = make_mask(mat, rain_node, r=True, g=True, b=True, x=-140, y=0)
    alpha = make_mask(mat, rain_node, a=True, x=-140, y=120)
    MEL.connect_material_property(rgb, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    MEL.connect_material_property(alpha, "", unreal.MaterialProperty.MP_OPACITY)

    MEL.recompile_material(mat)
    save_asset("/Game/VFX/M_TheWaves_RainSheet")
    return mat


def build_breaking_spray_material(mpc):
    mat = create_or_replace_asset(
        "M_TheWaves_BreakingSpray",
        "/Game/VFX",
        unreal.Material,
        unreal.MaterialFactoryNew(),
    )
    mat.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
    mat.set_editor_property("two_sided", True)
    # CRITICAL: Enable Instanced Static Mesh shader permutation so packaged builds NEVER fall back to opaque dark planes!
    mat.set_editor_property("used_with_instanced_static_meshes", True)

    uv_node = MEL.create_material_expression(mat, unreal.MaterialExpressionTextureCoordinate, -860, -200)
    world_pos = MEL.create_material_expression(mat, unreal.MaterialExpressionWorldPosition, -860, -80)
    p_time = make_mpc_param(mat, mpc, "Time", -860, 80)
    p_day = make_mpc_param(mat, mpc, "DaylightFactor", -860, 180)
    p_storm = make_mpc_param(mat, mpc, "StormDarkening", -860, 280)
    p_light = make_mpc_param(mat, mpc, "LightningFlash", -860, 380)

    spray_node = make_custom(
        mat,
        "BreakingSprayBillow",
        BREAKING_SPRAY_HLSL,
        ["UV", "WorldPos", "Time", "DaylightFactor", "StormDarkening", "LightningFlash"],
        unreal.CustomMaterialOutputType.CMOT_FLOAT4,
        -460,
        40,
    )
    MEL.connect_material_expressions(uv_node, "", spray_node, "UV")
    MEL.connect_material_expressions(world_pos, "", spray_node, "WorldPos")
    MEL.connect_material_expressions(p_time, "", spray_node, "Time")
    MEL.connect_material_expressions(p_day, "", spray_node, "DaylightFactor")
    MEL.connect_material_expressions(p_storm, "", spray_node, "StormDarkening")
    MEL.connect_material_expressions(p_light, "", spray_node, "LightningFlash")

    rgb = make_mask(mat, spray_node, r=True, g=True, b=True, x=-180, y=-40)
    raw_alpha = make_mask(mat, spray_node, a=True, x=-180, y=80)

    # Soft DepthFade so spray clouds never slice hard lines against buildings or water
    depth_fade = MEL.create_material_expression(mat, unreal.MaterialExpressionDepthFade, 40, 80)
    depth_fade.set_editor_property("fade_distance_default", 480.0)
    MEL.connect_material_expressions(raw_alpha, "", depth_fade, "Opacity")

    MEL.connect_material_property(rgb, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR)
    MEL.connect_material_property(depth_fade, "", unreal.MaterialProperty.MP_OPACITY)

    MEL.recompile_material(mat)
    save_asset("/Game/VFX/M_TheWaves_BreakingSpray")
    return mat


# =============================================================================
# 6. Niagara System Assets (or clean empty/template Niagara Systems) in /Game/VFX/
# =============================================================================
def build_niagara_vfx_assets():
    ensure_dir("/Game/VFX")
    created = []
    if not hasattr(unreal, "NiagaraSystemFactoryNew"):
        log("NiagaraSystemFactoryNew unavailable in this Python environment; skipping Niagara asset creation.")
        return created

    for sys_name in ["NS_TheWaves_Rain", "NS_TheWaves_BreakingSpray"]:
        full_path = f"/Game/VFX/{sys_name}"
        if EAL.does_asset_exist(full_path):
            ns = EAL.load_asset(full_path)
        else:
            factory = unreal.NiagaraSystemFactoryNew()
            ns = ASSET_TOOLS.create_asset(sys_name, "/Game/VFX", unreal.NiagaraSystem, factory)
        if ns is not None:
            save_asset(full_path)
            created.append(full_path)
        else:
            log(f"Warning: could not instantiate {full_path}")
    return created


def main():
    log("=== Building The Waves UE 5.9 Water, Glass, Deck Wash & VFX Assets ===")
    mpc = build_mpc()
    build_ocean_material(mpc)
    build_apartment_glass_material(mpc)
    build_ship_deck_wash_material(mpc)
    build_rain_sheet_material(mpc)
    build_breaking_spray_material(mpc)
    niagara_assets = build_niagara_vfx_assets()
    log(f"=== Completed! Built MPC + 5 Materials + {len(niagara_assets)} Niagara assets ===")


if __name__ == "__main__":
    main()
