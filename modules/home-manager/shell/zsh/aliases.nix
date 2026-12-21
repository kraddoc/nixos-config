{ ... }:

{
  programs.zsh.shellAliases = {
    l = "eza";
    ls = "eza -l";
    lsa = "eza -al";
    lst = "eza -T";
    lsat = "eza -aT";
    cat = "bat";
    gst = "git status";
    ff = "fastfetch";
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
