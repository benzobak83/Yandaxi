--!strict
-- Civilian catalog. Waiting animations are chosen independently.
export type Model = {model:string, outfit:number, style:string?}
local models: {Model} = {
    {model="0x1D63DA0DCFA98A51", outfit=0xEA5E0F7A}, -- vise-validate: model-hash (a_f_x_aa_trailerpark_mixed_mixed_low_00)
    {model="0x6F4A92E77592F563", outfit=0xD19CE11C, style="office"}, -- vise-validate: model-hash (a_m_x_aa_genpop_casual_mixed_mid_00)
    {model="0x359C45C3DC9C9E9C", outfit=0x6B1A931D, style="office"}, -- vise-validate: model-hash (a_f_x_aa_genpop_casual_mixed_mid_00)
    {model="0xBC385C3D47EC9E43", outfit=0xE7640CAA}, -- vise-validate: model-hash (a_m_x_aa_genpoprural_mixed_mixed_mid_00)
    {model="0x3586DA97ECCB1157", outfit=0x3F4D392B}, -- vise-validate: model-hash (a_f_x_aa_genpoprural_mixed_mixed_mid_00)
    {model="0xD224E0DA84676162", outfit=0x8CBF576E}, -- vise-validate: model-hash (a_m_x_aa_urbanredneck_mixed_mixed_mid_00)
    {model="0x2C78F1C4056EE13E", outfit=0xC6E0CD20}, -- vise-validate: model-hash (a_f_o_aa_genpopruralretiree_mixed_mixed_mid_00)
    {model="0x964E50D3F75B1144", outfit=0x3EBC3B59}, -- vise-validate: model-hash (a_m_x_aa_trailerpark_mixed_mixed_low_00)
    {model="0xAC9A0A25B567AAB7", outfit=0xCE8DD7BA}, -- vise-validate: model-hash (a_f_x_aa_genpopbasic_mixed_mixed_low_00)
    {model="0x7A6604249727B63F", outfit=0x6B1A931D, style="coast"}, -- vise-validate: model-hash (a_m_x_aa_tourist_casual_mixed_low_00)
    {model="0x41888B07BD8B3031", outfit=0x3EBC3B59, style="coast"}, -- vise-validate: model-hash (a_f_x_aa_activewearmature_sexy_mixed_high_00)
    {model="0x508FB07AF4A65DF1", outfit=0xEA5E0F7A}, -- vise-validate: model-hash (a_m_o_aa_genpopruralretiree_mixed_mixed_mid_00)
    {model="0x26C09D3DBE732A9C", outfit=0xCE8DD7BA, style="office"}, -- vise-validate: model-hash (a_f_x_aa_wealthymansion_casual_mixed_mid_00)
    {model="0xA408011B02B9EB48", outfit=0xAA168298}, -- vise-validate: model-hash (a_m_x_aa_genpoprural_mixed_mixed_low_00)
    {model="0xBD1DF3B1DC9F99DF", outfit=0x1B387452}, -- vise-validate: model-hash (a_f_x_aa_urbanredneck_mixed_mixed_mid_00)
    {model="0x32F1634AE46FB05C", outfit=0x4A2A516D}, -- vise-validate: model-hash (a_m_x_aa_partyredneck_mixed_mixed_mid_00)
    {model="0x64F175AFDB0E25AD", outfit=0xAB2E90FC}, -- vise-validate: model-hash (a_f_x_aa_partyredneck_mixed_mixed_mid_00)
    {model="0x571CB5EC54825BA3", outfit=0x1B387452}, -- vise-validate: model-hash (a_m_x_aa_genpopbasic_mixed_mixed_low_00)
    {model="0x71AC77A32783D779", outfit=0x5B4BF3B0}, -- vise-validate: model-hash (a_f_x_aa_genpoppoorrural_mixed_mixed_low_00)
    {model="0x0A9C6CB85D6DCE81", outfit=0xE6B50A84, style="industrial"}, -- vise-validate: model-hash (s_m_x_aa_warehouseworker_00)
    {model="0x1C05EF405FEA8E1E", outfit=0xC3CF4581}, -- vise-validate: model-hash (s_f_x_aa_shopkeepershoestafflow_00)
    {model="0x562F1C8B273BBE42", outfit=0x30799ED4, style="industrial"}, -- vise-validate: model-hash (s_m_x_aa_contractor_00)
    {model="0x2F792E16FB6D07AE", outfit=0xC3CF4581}, -- vise-validate: model-hash (s_f_x_aa_shopliquorlow_00)
    {model="0xE6903E92ED64AC62", outfit=0xAB2E90FC, style="industrial"}, -- vise-validate: model-hash (s_m_x_aa_deliverydriverindependent_00)
}
return models
