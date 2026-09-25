{ config, pkgs, lib, ... }:

{
  imports = [ ./subscriptions-module.nix ];

  programs.freetube.profiles = [
    # ---- /all/ (grey) ----
    {
      _id       = "allChannels";
      name      = "All Channels";
      bgColor   = "#859289";     # Everforest grey
      textColor = "#000000";     # black
      subscriptions = [ ];
    }

    # ---- /tech/ (blue) ----
    {
      _id       = "tech";
      name      = "Technology";
      bgColor   = "#7fbbb3";     # Everforest blue
      textColor = "#000000";
      subscriptions = [
        { handle = "@DistroTube";      name = "DistroTube"; }
        { handle = "@Computerphile";   name = "Computerphile"; }
        { handle = "@NoBoilerplate";   name = "No Boilerplate"; }
        { handle = "@vimjoyer";        name = "Vimjoyer"; }
        { handle = "@brenpoly";        name = "brenpoly"; }
        { handle = "@SebastianLague";  name = "Sebastian Lague"; }
        { handle = "@BreadOnPenguins"; name = "Bread on Penguins"; }
        { handle = "@TsodingDaily";    name = "Tsoding Daily"; }
        { handle = "@CoreDumpped";     name = "Core Dumped"; }
        { handle = "@visualkernel";    name = "Visual Kernel"; }
        { handle = "@kurzgesagt";      name = "Kurzgesagt – In a Nutshell"; }
      ];
    }

    # ---- /vg/ (green) ----
    {
      _id       = "vg";
      name      = "Video Games";
      bgColor   = "#a7c080";     # Everforest green
      textColor = "#000000";
      subscriptions = [
        { handle = "@NoclipDocs";        name = "/noclip"; }
        { handle = "@connorconquers";    name = "Connor Conquers"; }
        { handle = "@eurothug4000";      name = "eurothug4000"; }
        { handle = "@GMTK";              name = "Game Maker's Toolkit"; }
        { handle = "@JacobGeller";       name = "Jacob Geller"; }
        { handle = "@KatieAndCatburger"; name = "Katie and Catburger"; }
        { handle = "@MandaloreGaming";   name = "MandaloreGaming"; }
        { handle = "@RagnarRoxShow";     name = "RagnarRox"; }
        { handle = "@SsethTzeentach";    name = "SsethTzeentach"; }
        { handle = "@worm-girl";         name = "Worm Girl"; }
        { handle = "@Sav-vid";           name = "Sav"; }
        { handle = "@nocapsbb";          name = "nocaps"; }
        { handle = "@Volrusk";           name = "Volrusk"; }
      ];
    }

    # ---- /citbd/ (aqua) ----
    {
      _id       = "citbd";
      name      = "City Builders";
      bgColor   = "#83c092";     # Everforest aqua
      textColor = "#000000";
      subscriptions = [
        { handle = "@CityPlannerPlays"; name = "City Planner Plays"; }
        { handle = "@Cityburg";         name = "Cityburg"; }
        { handle = "@College-Builder";  name = "College Builder"; }
        { handle = "@Infrastructurist"; name = "Infrastructurist"; } 
        { handle = "@SkilzBuildz";      name = "SkilzBuildz"; } 
      ];
    }

    # ---- /deadl/ (purple) ----
    {
      _id       = "deadl";
      name      = "Deadlock";
      bgColor   = "#d699b6";     # Everforest purple
      textColor = "#000000";
      subscriptions = [
        { handle = "@DeadlockAir";   name = "Dead Air"; }
        { handle = "@NatanDeadlock"; name = "Natan"; }
      ];
    }

    # ---- /hy/ (yellow) ----
    {
      _id       = "hy";
      name      = "HyTale";
      bgColor   = "#dbbc7f";     # Everforest yellow
      textColor = "#000000";
      subscriptions = [
        { handle = "@kweebec"; name = "Kweebec Corner"; }
        { handle = "@Hytale";  name = "Hytale"; }
      ];
    }

    # ---- /colbuild/ (orange) ----
    {
      _id       = "colbuild";
      name      = "Colony Builders";
      bgColor   = "#e69875";     # Everforest orange
      textColor = "#000000";
      subscriptions = [
        { handle = "@Rat_Knight"; name = "Rat Knight"; }
        { handle = "@Donny-SoS";  name = "The Dondorian Times"; }
      ];
    }
    
    # ---- /sim/ (orange) ----
    {
      _id       = "simulator";
      name      = "Simulators";
      bgColor   = "#e69875";     # Everforest orange
      textColor = "#000000";
      subscriptions = [ 
        { handle = "@boguekerbal";      name = "Bogue"; }
        { handle = "@astroleonardoksp"; name = "Leonardo"; }
        { handle = "@MattLowne";        name = "Matt Lowne"; }
        { handle = "@glidingsprxy";     name = "glidingsprxy"; }
        { handle = "@Trupen";           name = "Trupen"; }
        { handle = "@DoshDoshington";   name = "DoshDoshington"; }
      ];
    }

    # ---- /mc/ (red) ----
    {
      _id       = "mc";
      name      = "Minecraft";
      bgColor   = "#e67e80";     # Everforest red
      textColor = "#FFFFFF";     # white for contrast
      subscriptions = [
        { handle = "@AsianHalfSquat";  name = "AsianHalfSquat"; }
        { handle = "@azrels";          name = "azrel"; }
        { handle = "@Brickfarmer10";   name = "Brickfarmer10"; }
        { handle = "@Cosmxnautic";     name = "Cosmonautic"; }
        { handle = "@croissantcat";    name = "Croissant Cat"; }
        { handle = "@daitadori";       name = "dai"; }
        { handle = "@demonjoeTV";      name = "demonjoeTV"; }
        { handle = "@EnderVerseMC";    name = "EnderVerse"; }
        { handle = "@flowstatevideo";  name = "flowstate"; }
        { handle = "@fWhip";           name = "fWhip"; }
        { handle = "@justpeachyplays"; name = "just peachy"; }
        { handle = "@LifeOreMC";       name = "LifeOre"; }
        { handle = "@imagoloopy";      name = "Loopy"; }
        { handle = "@lulubellemc";     name = "LuluBelleMC"; }
        { handle = "@manofdutch";      name = "manofdutch"; }
        { handle = "@mrpancake4343";   name = "mrpancake4343"; }
        { handle = "@NoxusMods";       name = "Noxus"; }
        { handle = "@polartt";         name = "polartt"; }
        { handle = "@RedLikeRanger";   name = "Redranger"; }
        { handle = "@shovel241";       name = "shovel241"; }
        { handle = "@sir_color";       name = "SirColor"; }
        { handle = "@Snifferish";      name = "Snifferish"; }
        { handle = "@synn000";         name = "synn0"; }
        { handle = "@tidsss";          name = "Tids"; }
        { handle = "@TrixyBlox";       name = "TrixyBlox"; }
        { handle = "@Wifies";          name = "Wifies"; }
        { handle = "@Farcr-NML";       name = "Farcr"; }
        { handle = "@Hecco56";         name = "Hecco"; }
        { handle = "@halfwaygaming";   name = "Halfway Gaming"; }
        { handle = "@RenlyBuilds";     name = "Renly"; }
        { handle = "@TinyCraft";       name = "TinyCraft"; }
      ];
    }

    # ---- /beth/ (bg4) ----
    {
      _id       = "beth";
      name      = "Bethesda";
      bgColor   = "#5c6a72";     # Everforest bg4
      textColor = "#FFFFFF";
      subscriptions = [
        { handle = "@BeyondSkyrimOfficial"; name = "Beyond Skyrim"; }
        { handle = "@Di0nysys";             name = "Di0"; }
        { handle = "@ProjectTamriel";       name = "Project Tamriel"; }
        { handle = "@Rebelzize";            name = "Rebelzize"; }
        { handle = "@TamrielRebuilt";       name = "TamrielRebuilt"; }
        { handle = "@DeityVengy";           name = "DeityVengy"; }
      ];
    }

    # ---- /nat/ (bg3) ----
    {
      _id       = "nat";
      name      = "Nature";
      bgColor   = "#4c555b";     # Everforest bg3
      textColor = "#FFFFFF";
      subscriptions = [
        { handle = "@OutdoorBoys";         name = "Outdoor Boys"; }
        { handle = "@tanksfornothin";      name = "tanks for nothin"; }
        { handle = "@TendingTheGarden";    name = "Tending The Garden"; }
        { handle = "@TheUrbanRescueRanch"; name = "The Urban Rescue Ranch"; }
      ];
    }

    # ---- /lit/ (bg2) ----
    {
      _id       = "lit";
      name      = "Literature";
      bgColor   = "#3b444b";     # Everforest bg2
      textColor = "#FFFFFF";
      subscriptions = [
        { handle = "@mattrhodesart";     name = "Matt Rhodes"; }
        { handle = "@lilystheartist";    name = "LilyS"; }
        { handle = "@katealexandra8960"; name = "Kate Alexandra"; }
        { handle = "@joshczuba";         name = "Josh Czuba"; }
        { handle = "@ManCarryingThing";  name = "Man Carrying Thing"; }
      ];
    }

    # ---- /gd/ (bg1) ----
    {
      _id       = "gd";
      name      = "Gamedev";
      bgColor   = "#343f44";     # Everforest bg1
      textColor = "#FFFFFF";
      subscriptions = [ { handle = "@MishMash95";  name = "MishMash"; } ];
    }

    # ---- /ck/ (bg0) ----
    {
      _id       = "ck";
      name      = "Cooking";
      bgColor   = "#2d353b";     # Everforest bg0 (darkest)
      textColor = "#FFFFFF";
      subscriptions = [
        { handle = "@IanKyo";               name = "Ian Fujimoto"; }
        { handle = "@andy_cooks";           name = "Andy Cooks"; }
        { handle = "@aragusea";             name = "Adam Ragusea"; }
        { handle = "@cooking_haru";         name = "쿠킹하루 Cooking Haru :)"; }
        { handle = "@kindladykitchen";      name = "따뜻한 여사 kind lady"; }
        { handle = "@TastingHistory";       name = "Tasting History with Max Miller"; }
        { handle = "@TheMediterraneanDish"; name = "The Mediterranean Dish"; }
        { handle = "@DerekSarnoChef";       name = "Derek Sarno"; }
        { handle = "@1930sSurvivalKitchen"; name = "Survival Kitchen 1930"; }
        { handle = "@mythicalkitchen";      name = "Mythical Kitchen"; }
        { handle = "@thedivinechef";        name = "The Divine Chef"; }
        { handle = "@TheVeganGym";          name = "The Vegan Gym"; }
        { handle = "@CHEFSLABO";            name = "CHEF'S LABO | Cook at home like a PRO"; }
      ];
    }
    
    # ---- /fit/ (bg4) ----
    {
      _id       = "ft";
      name      = "Fitness";
      bgColor   = "#5c6a72";     # Everforest bg4
      textColor = "#FFFFFF";
      subscriptions = [
        { handle = "@calisthenicsnerd";       name = "Kevin Zhang"; }
        { handle = "@HybridCalisthenics";     name = "Hybrid Calisthenics"; }
        { handle = "@colinmurrayYT";          name = "Colin Murray"; }
        { handle = "@JeremyEthier";           name = "Jeremy Ethier"; }
        { handle = "@CHRISHERIA";             name = "CHRIS HERIA"; }
        { handle = "@TylerTong";              name = "Tyler Tong"; }
        { handle = "@MovementbyDavid";        name = "MovementbyDavid"; }
      ];
    }
  ];
}
