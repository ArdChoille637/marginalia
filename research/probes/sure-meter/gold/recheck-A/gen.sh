#!/bin/sh
# generate picks.tsv: code work book stanzaIdx pos S K st en nlines
BK=/Volumes/ExtSSD/Claude/marginalia-build/data/r27-gold/books
BX='^(Socii cratera coronant\.|Et certamen erat, Corydon cum Thyrside, magnum\.|Namque canebat uti——|Ut vidi, ut perii, ut me malus abstulit error\.|——Putavi|Stultus ego huic nostræ similem\.|Ducite ab urbe domum, mea carmina, ducite Daphnin\.|Vesper adest, juvenes, consurgite\. Vesper Olympo|Expectata diu vix tandem lumina tollit\.|Jam veniet virgo, jam dicetur Hymenæus\.|Arva, beata Petamus arva!)$'
DX='^(Poet|Pennant|Child|Father|Banner and Pennant|Banner|The Centenarian|Terminus)\.$'
: > picks.tsv; : > stanzas-all.tsv
while IFS='	' read code work book s e k flags; do
  D=0; W=0; X=""
  case ",$flags," in *,D,*) D=1;; esac
  case "$flags" in *W*) W=1;; esac
  case "$flags" in *BOTHIE*) X="$BX";; *DRUM*) X="$DX";; esac
  awk -v D=$D -v W=$W -v X="$X" -v B=$book -v S=$s -v E=$e -f stz.awk whole.tsv $BK/$book.txt > st.tmp
  case "$flags" in
    XR=*) r=${flags#XR=}; a=${r%-*}; b=${r#*-}; awk -F'\t' -v a=$a -v b=$b '!($2>=a && $3<=b)' st.tmp > st2.tmp;;
    XI=*) i=${flags#XI=}; awk -F'\t' -v i=$i '$1!=i' st.tmp > st2.tmp;;
    *) cp st.tmp st2.tmp;;
  esac
  awk -F'\t' -v c=$code '{print c"\t"$0}' st2.tmp >> stanzas-all.tsv
  awk -F'\t' -v K=$k -v c="$code" -v w="$work" -v bk=$book '
    $4>=2 && $5==0 && $6 !~ /^(\*|\[Footnote|\([0-9]+\) )/ { e++; row[e]=$0 }
    END { for (i=1;i<=K;i++) { p=int((i-0.5)*e/K)+1; if (p in done) continue; done[p]=1; split(row[p],r,"\t"); printf "%s\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", c, w, bk, r[1], p, e, K, r[2], r[3], r[4] } }' st2.tmp >> picks.tsv
done < works.tsv
