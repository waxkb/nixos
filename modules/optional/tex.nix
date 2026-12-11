# description: LaTeX toolchain (texliveSmall)
{
  pkgs,
  ...
}:
let
  tex = pkgs.texliveSmall.withPackages (
    ps: with ps; [
      # keep-sorted start
      babel
      biber
      biblatex
      biblatex-chicago
      csquotes
      fancyhdr
      latexindent
      latexmk
      mdframed
      mhchem
      needspace
      newtx
      siunitx
      thmtools
      tikz-cd
      xstring
      zref
      # keep-sorted end
    ]
  );
in
{
  environment.systemPackages = [ tex ];
}
