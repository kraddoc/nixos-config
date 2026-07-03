{ config, pkgs, ... }:

{
  programs.zsh.shellAliases = {
    l = "eza";
    ls = "eza -l";
    lsa = "eza -al";
    lst = "eza -T";
    lsat = "eza -aT";
    cat = "bat";
    za = "zattach";
    gst = "git status";
    ff = "fastfetch";
    nxsw = "nh os switch --out-link /tmp/nh-result";
    nxupd = "nh os switch --update --out-link /tmp/nh-result";
    nxcl = "nh clean all --keep 5";
    cd = "z";
    ".." = "z ..";
    "..." = "z ../..";
    "...." = "z ../../..";
    "....." = "z ../../../..";
    ps = "procs";
    pst = "procs -t";
    df = "dysk";
    du = "dust";
    cc = "clear";
  };
}
