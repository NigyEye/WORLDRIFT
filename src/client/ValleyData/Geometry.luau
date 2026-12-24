local data = script.Parent
return {
    Palette = {{69, 86, 91}, {90, 108, 118}, {119, 136, 141}, {87, 105, 72}, {118, 137, 91}, {132, 142, 103}, {136, 143, 150}, {160, 158, 145}},
    WestTerraces = table.concat({require(data["WestTerraces1"]), require(data["WestTerraces2"]), require(data["WestTerraces3"])}),
    EastTerraces = table.concat({require(data["EastTerraces1"]), require(data["EastTerraces2"]), require(data["EastTerraces3"])}),
    RiverBed = table.concat({require(data["RiverBed1"])}),
    SakuraPath = table.concat({require(data["SakuraPath1"])}),
}
