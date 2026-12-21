"""Bind original glTF textures through local materials supporting Nanite."""
import unreal as u
import build_water_and_atmosphere as water

M = u.MaterialEditingLibrary
P = u.MaterialProperty
S = u.MaterialSamplerType
root = '/Game/Assets/CC0/maritime/ship_pinnace/ship_pinnace_2k/'

def linen_light(mat, node, mpc):
    # Modest light transmitted through canvas, tracking the solar cycle.
    thru = water.make_custom(mat,'Canvas transmission',
        'return Albedo.rgb * Day * (0.44 - 0.18 * Storm);',
        ['Albedo','Day','Storm'],u.CustomMaterialOutputType.CMOT_FLOAT3,-200,530)
    M.connect_material_expressions(node,'',thru,'Albedo')
    for i,(param,label) in enumerate([('DaylightFactor','Day'),('StormDarkening','Storm')]):
        M.connect_material_expressions(water.make_mpc_param(mat,mpc,param,-850,650+140*i),'',thru,label)
    M.connect_material_property(thru,'',P.MP_EMISSIVE_COLOR)

def texture(mat,name,sampler,y):
    tex=u.load_asset(root+'Textures/'+name)
    assert tex, name
    node=M.create_material_expression(mat,u.MaterialExpressionTextureSample,-850,y)
    node.set_editor_property('texture',tex)
    node.set_editor_property('sampler_type',sampler)
    u.log(f'PinnaceMap {name} {tex.get_editor_property("compression_settings")} srgb={tex.get_editor_property("srgb")}')
    return node

def rebuild(mpc):
    for suffix in ('deck','hull','rigging','sails','aft','interior','details'):
        name='ship_pinnace_'+suffix
        mesh=u.load_asset(root+'StaticMeshes/'+name)
        mat=water.create_or_replace_asset('M_'+name,'/Game/Maritime',u.Material,u.MaterialFactoryNew())
        mat.set_editor_property('used_with_nanite',True)
        mat.set_editor_property('two_sided',True)
        albedo=texture(mat,name+'_diff',S.SAMPLERTYPE_COLOR,-500)
        M.connect_material_property(albedo,'RGB',P.MP_BASE_COLOR)
        if suffix=='sails':
            mat.set_editor_property('blend_mode',u.BlendMode.BLEND_MASKED)
            M.connect_material_property(albedo,'A',P.MP_OPACITY_MASK)
            linen_light(mat,albedo,mpc)
        normal=texture(mat,name+'_nor_gl',S.SAMPLERTYPE_NORMAL,-140)
        M.connect_material_property(normal,'RGB',P.MP_NORMAL)
        metal=suffix not in ('deck','interior')
        rough=texture(mat,(name+'_metal-' if metal else '')+name+'_rough',S.SAMPLERTYPE_LINEAR_COLOR,220)
        M.connect_material_property(rough,'G',P.MP_ROUGHNESS)
        if metal:
            M.connect_material_property(rough,'B',P.MP_METALLIC)
        M.recompile_material(mat)
        water.save_asset('/Game/Maritime/M_'+name)
        mesh.set_material(0,mat)
        assert u.EditorAssetLibrary.save_loaded_asset(mesh,False)
