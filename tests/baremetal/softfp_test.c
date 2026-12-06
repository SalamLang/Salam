#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <math.h>
#include "../../std/baremetal/softfp.c"
static uint64_t rs = 88172645463325252ull;
static uint64_t rnd(void){ rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs; }
static uint64_t pick(void){
  uint64_t r = rnd();
  switch (r % 8) {
    case 0: return rnd();
    case 1: return rnd() & 0x800FFFFFFFFFFFFFull;
    case 2: return (rnd() & 0x800FFFFFFFFFFFFFull) | ((uint64_t)(1000 + rnd()%48) << 52);
    case 3: { double d = (double)(int64_t)(rnd()%2000000) - 1000000; d /= (double)(1+rnd()%1000); uint64_t u; memcpy(&u,&d,8); return u; }
    case 4: return (rnd() & 0x800FFFFFFFFFFFFFull) | ((uint64_t)(1+rnd()%2046) << 52);
    case 5: return (rnd() & 0x800FFFFFFFFFFFFFull) | ((uint64_t)(1020 + rnd()%8) << 52);
    case 6: { uint64_t sp[] = {0,0x8000000000000000ull,0x7FF0000000000000ull,0xFFF0000000000000ull,0x3FF0000000000000ull,0x0000000000000001ull,0x7FEFFFFFFFFFFFFFull}; return sp[rnd()%7]; }
    default: return (rnd() & 0x800FFFFFFFFFFFFFull) | ((uint64_t)(1+rnd()%2046) << 52);
  }
}
static int bad = 0;
static int isnan64(uint64_t u){ return (u&0x7FF0000000000000ull)==0x7FF0000000000000ull && (u&0xFFFFFFFFFFFFFull); }
static void chk(const char*n, uint64_t a, uint64_t b, uint64_t got, uint64_t exp){
  if (isnan64(got)&&isnan64(exp)) return;
  if (got!=exp && bad<20){ bad++; printf("%s %016llx %016llx got %016llx exp %016llx\n", n,(unsigned long long)a,(unsigned long long)b,(unsigned long long)got,(unsigned long long)exp);} }
int main(void){
  for (int i=0;i<3000000;i++){
    uint64_t a=pick(), b=pick(); double x,y; memcpy(&x,&a,8); memcpy(&y,&b,8);
    double r; uint64_t u;
    r=x+y; memcpy(&u,&r,8); chk("add",a,b,sf_adddf3(a,b),u);
    r=x-y; memcpy(&u,&r,8); chk("sub",a,b,sf_subdf3(a,b),u);
    r=x*y; memcpy(&u,&r,8); chk("mul",a,b,sf_muldf3(a,b),u);
    r=x/y; memcpy(&u,&r,8); chk("div",a,b,sf_divdf3(a,b),u);
    float f=(float)x; uint32_t fu; memcpy(&fu,&f,4); uint32_t g=sf_truncdfsf2(a);
    if (!(g==fu || ((g&0x7F800000)==0x7F800000 && (fu&0x7F800000)==0x7F800000 && (g&0x7FFFFF) && (fu&0x7FFFFF))) && bad<20){bad++;printf("trunc %016llx got %08x exp %08x\n",(unsigned long long)a,g,fu);}
    float f2; uint32_t ru=(uint32_t)rnd(); memcpy(&f2,&ru,4); double e=(double)f2; memcpy(&u,&e,8); chk("ext",ru,0,sf_extendsfdf2(ru),u);
    int64_t iv=(int64_t)rnd() >> (rnd()%63); double d=(double)iv; memcpy(&u,&d,8); chk("floatdi",iv,0,sf_floatdidf(iv),u);
    uint64_t uv=rnd()>>(rnd()%63); d=(double)uv; memcpy(&u,&d,8); chk("floatundi",uv,0,sf_floatundidf(uv),u);
    float fl=(float)iv; uint32_t flu; memcpy(&flu,&fl,4); if (sf_floatdisf(iv)!=flu && bad<20){bad++;printf("floatdisf %lld\n",(long long)iv);}
    if (fabs(x) < 9e18 && !isnan(x)) { if (sf_fixdfdi(a)!=(int64_t)x && bad<20){bad++;printf("fixdi %016llx\n",(unsigned long long)a);} }
    if (fabs(f) < 9e18 && !isnan(f)) { if (sf_fixsfdi(fu)!=(int64_t)f && bad<20){bad++;printf("fixsfdi %08x\n",fu);} }
    if (f >= 0 && f < 1.8e19 && !isnan(f)) { if (sf_fixunssfdi(fu)!=(uint64_t)f && bad<20){bad++;printf("fixunssfdi %08x\n",fu);} }
    if (fabs(x) < 2e9 && !isnan(x)) { if (sf_fixdfsi(a)!=(int32_t)x && bad<20){bad++;printf("fixsi %016llx\n",(unsigned long long)a);} }
    if (!isnan(x)&&!isnan(y)){ int lt=sf_ltdf2(a,b)<0, le=sf_ledf2(a,b)<=0, gt=sf_gtdf2(a,b)>0, ge=sf_gedf2(a,b)>=0, eq=sf_eqdf2(a,b)==0;
      if ((lt!=(x<y)||le!=(x<=y)||gt!=(x>y)||ge!=(x>=y)||eq!=(x==y)) && bad<20){bad++;printf("cmp %016llx %016llx\n",(unsigned long long)a,(unsigned long long)b);} }
  }
  printf("done bad=%d\n",bad); return bad!=0;
}
