--!strict
-- Civilian model, complete outfit and waiting animation. Independent of City customer IDs.
export type Model = {model: string, outfit: number, idle: number}
local IDLE_A, IDLE_B = 0xA98783F1, 0xC6315488
local models: {Model} = {
    {model="0x1D63DA0DCFA98A51", outfit=0xEA5E0F7A, idle=IDLE_A}, -- vise-validate: model-hash (a_f_x_aa_trailerpark_mixed_mixed_low_00)
    {model="0x6F4A92E77592F563", outfit=0xD19CE11C, idle=IDLE_B}, -- vise-validate: model-hash (a_m_x_aa_genpop_casual_mixed_mid_00)
    {model="0x359C45C3DC9C9E9C", outfit=0x6B1A931D, idle=IDLE_A}, -- vise-validate: model-hash (a_f_x_aa_genpop_casual_mixed_mid_00)
    {model="0xBC385C3D47EC9E43", outfit=0xE7640CAA, idle=IDLE_B}, -- vise-validate: model-hash (a_m_x_aa_genpoprural_mixed_mixed_mid_00)
    {model="0x3586DA97ECCB1157", outfit=0x3F4D392B, idle=IDLE_A}, -- vise-validate: model-hash (a_f_x_aa_genpoprural_mixed_mixed_mid_00)
    {model="0xD224E0DA84676162", outfit=0x8CBF576E, idle=IDLE_B}, -- vise-validate: model-hash (a_m_x_aa_urbanredneck_mixed_mixed_mid_00)
    {model="0x2C78F1C4056EE13E", outfit=0xC6E0CD20, idle=IDLE_A}, -- vise-validate: model-hash (a_f_o_aa_genpopruralretiree_mixed_mixed_mid_00)
    {model="0x964E50D3F75B1144", outfit=0x3EBC3B59, idle=IDLE_B}, -- vise-validate: model-hash (a_m_x_aa_trailerpark_mixed_mixed_low_00)
}
return models
