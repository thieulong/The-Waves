import unreal as u
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import build_world as w
import build_water_and_atmosphere as water

mel=u.MaterialEditingLibrary
mpc=u.load_asset('/Game/Water/MPC_TheWavesWater')
water.build_ocean_material(mpc)
water.build_breaking_spray_material(mpc)
mat=water.create_or_replace_asset('M_Estuary','/Game/Maritime',u.Material,u.MaterialFactoryNew())
mat.set_editor_property('two_sided',True)
rgb=mel.create_material_expression(mat,u.MaterialExpressionVertexColor,-850,-100)
wp=mel.create_material_expression(mat,u.MaterialExpressionWorldPosition,-850,210)
base=water.make_custom(mat,'Shore grain',"""
float3 p=P.xyz*.01;
// Alpha selects a surface finish. Preserve simple shading on distant terrain.
float3 a=frac(floor(p*42.)*.1031);
a+=dot(a,a.yzx+33.33);
float grain=frac((a.x+a.y)*a.z);
float3 c=Tint.rgb*(.93+.14*grain);
float3 norm=abs(normalize(cross(ddx(p),ddy(p))+1e-8));
float2 wall=float2(norm.x>norm.y?p.y:p.x,p.z);
float2 proj=norm.z>.72?p.xy:wall;
float3 masonry=Texture2DSample(Brick,BrickSampler,proj*float2(.28,-.28)).rgb;
float3 finish=Texture2DSample(Stucco,StuccoSampler,proj*float2(.24,-.24)).rgb;
float3 paving=Texture2DSample(Asphalt,AsphaltSampler,p.xy*.16).rgb;
if (Kind<.1) {
    float vertical=frac((p.z-2.72)/3.12);
    float blind=step(.69,frac(floor(p.z/3.12)*.473+floor(wall.x*.32)*.549));
    float3 sky=float3(.045,.073,.098)*(.7+.3*sin(wall.x*.74+p.z*.49));
    return .28*c+sky*(.28+.71*vertical)+blind*float3(.13,.098,.055)*smoothstep(.29,.42,vertical);
}
if (Kind<.35) c=lerp(c,c*(.31+4.3*masonry),.83);
else if (Kind<.7) c*=.50+1.63*finish;
else if (Kind<.89) c*=.42+5.2*paving;
if (Kind<.7) {
    float storey=frac((p.z-1.74)/3.12);
    c*=lerp(.60,1.,smoothstep(1.8,3.3,p.z))*(1.-.16*smoothstep(.86,1.,storey));
}
return c*lerp(.48,1.,smoothstep(.08,.9,p.z));
""",['Tint','P','Kind','Brick','Stucco','Asphalt'],u.CustomMaterialOutputType.CMOT_FLOAT3,-400,-160)
for index,(pin,name) in enumerate([('Brick','brick_wall_02'),('Stucco','concrete_wall_006'),('Asphalt','asphalt_04')]):
    node=mel.create_material_expression(mat,u.MaterialExpressionTextureObject,-1100,400+index*220)
    tex=u.load_asset('/Game/Materials/Textures/'+name+'/'+name+'_diff_2k')
    assert tex
    node.set_editor_property('texture',tex)
    assert mel.connect_material_expressions(node,'',base,pin)
mel.connect_material_expressions(rgb,"A",base,"Kind")
mel.connect_material_expressions(rgb,"",base,"Tint")
mel.connect_material_expressions(wp,"",base,"P")
mel.connect_material_property(base,"",u.MaterialProperty.MP_BASE_COLOR)
rough=water.make_custom(mat,"Finish","return lerp(.19,.83,smoothstep(.08,.18,Kind));",["Kind"],u.CustomMaterialOutputType.CMOT_FLOAT1,-400,240)
mel.connect_material_expressions(rgb,"A",rough,"Kind")
mel.connect_material_property(rough,'',u.MaterialProperty.MP_ROUGHNESS)
mel.recompile_material(mat)
water.save_asset('/Game/Maritime/M_Estuary')
u.log('Stage eight materials saved')
