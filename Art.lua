-- Written by tools/build_art.py. Boxes are { left, top, width, height } on a 200x200 canvas.
local _, ns = ...

ns.CANVAS = 200
ns.SKINS = {
    { key = "nib", title = "Nib", bead = { 129, 33 }, head = { 84, 74, -30 }, mark = { 92, 21 }, earl = { 70, 92 }, earr = { 134, 88 } },
    { key = "morel", title = "Morel", bead = { 112, 24 }, head = { 64, 56, -32 }, mark = { 143, 21 }, earl = { 56, 112 }, earr = { 144, 112 } },
    { key = "wick", title = "Wick", bead = { 100, 34 }, head = { 74, 66, -14 }, mark = { 134, 23 }, earl = { 56, 96 }, earr = { 144, 96 } },
    { key = "pebble", title = "Pebble", bead = { 100, 32 }, head = { 74, 64, -16 }, mark = { 134, 23 }, earl = { 62, 84 }, earr = { 138, 84 } },
    { key = "coglet", title = "Coglet", bead = { 100, 32 }, head = { 72, 70, -14 }, mark = { 134, 23 }, earl = { 48, 100 }, earr = { 152, 100 } },
}
ns.COLORS = {
    { key = "own", title = "Original" },
    { key = "moss", title = "Moss" },
    { key = "frost", title = "Frost" },
    { key = "plum", title = "Plum" },
}
ns.ART = {
    shadow = { 40, 176, 120, 20 },
    eyes = { 60, 104, 80, 40 },
    facecalm = { 52, 104, 96, 48 },
    facehappy = { 52, 104, 96, 48 },
    facewow = { 52, 104, 96, 48 },
    facesleep = { 52, 104, 96, 48 },
    faceyawn = { 52, 104, 96, 48 },
    facedead = { 52, 104, 96, 48 },
    facedizzy = { 52, 104, 96, 48 },
    stars = { 0, 0, 200, 200 },
    star = { -16, -16, 32, 32 },
    heart = { -16, -16, 32, 32 },
    sparks = { 168, 60, 32, 32 },
    bigz = { 146, 34, 32, 32 },
    smallz = { 166, 12, 32, 32 },
    halo = { -20, -20, 40, 40 },
    bead = { -20, -20, 40, 40 },
    shine = { -20, -20, 40, 40 },
    questdone = { -16, -22, 32, 44 },
    lampglow = { -26, -38, 52, 52 },
    packback = { 124, 88, 76, 96 },
    hoodshade = { 52, 96, 96, 72 },
    hoodeyes = { 60, 104, 80, 40 },
    inkdrop = { -16, -16, 32, 32 },
    mossfleck = { -16, -16, 32, 32 },
    flameglow = { -20, -20, 40, 40 },
}
ns.HATS = {
    travelpin = { title = "Explorer's star", where = "head", box = { -36, -44, 72, 72 } },
    championpin = { title = "Champion's pin", where = "head", box = { -36, -44, 72, 72 } },
    quest = { title = "Quest marker", where = "over", box = { -16, -22, 32, 44 } },
    fishing = { title = "Fishing hat", where = "head", box = { -36, -44, 72, 72 } },
    chef = { title = "Chef's hat", where = "head", box = { -36, -44, 72, 72 } },
    wizard = { title = "Wizard hat", where = "head", box = { -36, -44, 72, 72 } },
    goggles = { title = "Engineer's goggles", where = "face", box = { 56, 104, 88, 38 } },
    miner = { title = "Miner's helmet", where = "head", box = { -36, -44, 72, 72 } },
    backpack = { title = "Adventurer's backpack", where = "body", box = { 40, 146, 120, 40 } },
    pirate = { title = "Pirate hat", where = "head", box = { -36, -44, 72, 72 } },
    hood = { title = "Tattered hood", where = "hood", box = { 40, 76, 120, 104 } },
    winter = { title = "Winter hat", where = "head", box = { -36, -44, 72, 72 } },
    witch = { title = "Witch hat", where = "head", box = { -36, -44, 72, 72 } },
}
