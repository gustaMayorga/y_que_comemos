import json,subprocess,sys
from concurrent.futures import ThreadPoolExecutor
T="sand_01 gravelly_sand asphalt_02 asphalt_04 concrete_floor_worn_001 painted_plaster_wall clay_plaster yellow_plaster_02 red_brick_03 container_side corrugated_iron_02 rusty_painted_metal blue_metal_plate hessian_230 weathered_brown_planks rock_boulder_dry palm_tree_bark".split()
H="kloofendal_43d_clear_puresky kloofendal_48d_partly_cloudy_puresky belfast_sunset_puresky industrial_sunset_puresky".split()
def g(u,o): subprocess.run(["curl","-sfL","-m","50","--retry","2","-A","game-asset-fetch/1.0","-o",o,u],check=False)
def j(a):
    g("https://api.polyhaven.com/files/"+a,a+".json"); d=json.load(open(a+".json"))
    if a in H: g(d["hdri"]["2k"]["hdr"]["url"],a+".hdr"); return
    for k,o in(("Diffuse","d"),("nor_gl","n"),("arm","a"),("Rough","r")):
        if k in d: g(d[k]["1k"]["jpg"]["url"],f"{a}_{o}.jpg")
        else: print(a,"sin",k,list(d))
with ThreadPoolExecutor(8) as e: list(e.map(j,T+H))
