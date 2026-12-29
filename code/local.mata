version 17
mata:
mata set matalnum on
// Common rate ratio with a separate intercept per stratum. The residuals
// sum to zero at the root. The derivative is the conditional information.
real rowvector od_level(real matrix D, real matrix E, real colvector score)
{
    real scalar b, iter, info, db
    real colvector n, p
    b=0
    n=rowsum(D)
    for(iter=1;iter<=40;iter++) {
        p=exp(b):*E[.,2]:/(E[.,1]+exp(b):*E[.,2])
        score=D[.,2]-n:*p
        info=sum(n:*p:*(1:-p))
        assert(info>0 & info<.)
        db=sum(score)/info
        if(abs(db)<1e-11) break
        b=b+min((2,max((-2,db))))
    }
    assert(iter<=40 & abs(sum(score))<1e-5)
    return((b,info))
}

// Columns are reference and index in 2023, then reference and index in 2024.
// Profile the year-by-stratum and group-by-stratum fixed effects by satisfying
// the four margins. The single free fitted count shift solves a quadratic.
real rowvector od_trend(real matrix D, real matrix E, real colvector score)
{
    real scalar b, low, high, k, info
    real colvector a,c,d,f,off,z,B,C,x
    real matrix mu
    a=D[.,1]
    c=D[.,2]
    d=D[.,3]
    f=D[.,4]
    off=(E[.,1]:*E[.,4]):/(E[.,2]:*E[.,3])
    low=-8
    high=8
    for(k=1;k<=52;k++) {
        b=(low+high)/2
        z=exp(b):*off
        B=a+f+z:*(c+d)
        C=a:*f-z:*c:*d
        x=(-2:*C):/(B+sqrt(B:^2-4:*(1:-z):*C))
        if(sum(x)>0) high=b
        else low=b
    }
    mu=(a+x,c-x,d-x,f+x)
    assert(min(mu)>0 & max(mu)<. & abs(sum(x))<1e-5)
    score=-x
    info=sum(1:/rowsum(1:/mu))
    return((b,info))
}

// Input is sorted by place. Sum the profiled scores over state clusters.
void od_model(real matrix out, real rowvector meta, real colvector ok,
              real matrix Y, real matrix W, real colvector place,
              real scalar total, real scalar checks, real matrix reps)
{
    real matrix E, D, P, H
    real colvector state, score, ix, v, cities
    real scalar G, n, b, info, se, q, n0, n1, vs, i
    real rowvector fit, ans, header
    ix=selectindex(ok)
    if(rows(ix)<=10) return
    D=Y[ix,.]
    E=W[ix,.]
    assert(min(E)>0)
    cities=place[ix]
    state=floor(cities:/1000)
    P=panelsetup(state,1)
    G=rows(P)
    if(G<=10 | min(colsum(D))<=10) return
    n=rows(panelsetup(cities,1))
    score=J(rows(D),1,0)
    if(cols(D)==4) fit=od_trend(D,E,score)
    else fit=od_level(D,E,score)
    b=fit[1]
    info=fit[2]
    v=panelsum(score,P)
    se=sqrt(G/(G-1)*sum(v:^2))/info
    q=invttail(G-1,.025/checks)
    ans=exp(b:+q*se*(0,-1,1))
    if(cols(D)==4) ans=100*(ans:-1)
    n0=sum(D[.,1])
    n1=sum(D[.,2])
    header=(n,round(100*sum(D)/total,.1),G)
    out=out\(meta,header,ans,n0,n1,.,.)
    if(rows(reps)==0) return
    // Refits retain the full-sample strata including valid replicate zeros.
    assert(cols(reps)==160 & cols(D)==2 & meta[4]==2024)
    vs=0
    for(i=1;i<=80;i++) {
        H=reps[ix,(i,i+80)]
        assert(min(rowsum(H))>0)
        fit=od_level(D,H,score)
        vs=vs+(fit[1]-b)^2
    }
    vs=vs*(4/80)
    q=invnormal(1-.025/checks)
    ans=exp(b:+q*sqrt(1/info+vs)*(0,-1,1))
    out=out\(4,meta[2..6],header,ans,n0,n1,sqrt(vs),1/sqrt(info))
}

// Fill absent combinations with zeros. Preserve informative zero deaths.
real matrix od_grid(real colvector index, real colvector key, real matrix x, real scalar K)
{
    real matrix M
    real scalar k, w
    real colvector i
    w=cols(x)
    M=J(max(index),w*K,0)
    for(k=1;k<=K;k++) {
        i=selectindex(key:==k)
        if(rows(i)>0) M[index[i],((k-1)*w+1)..(k*w)]=x[i,.]
    }
    return(M)
}
void od_fit_all(real matrix out,real scalar contrast,real scalar design,
                real rowvector totals,real scalar replicate)
{
    real matrix D,N,E,R,Alt,none
    real colvector idx,key,place,valid,have,ok,yes
    real scalar j, year, survey, pair, K, cutoff
    real rowvector cols2, header
    idx=st_data(.,"idx")
    key=st_data(.,"key")
    pair=contrast>2
    K=4
    D=od_grid(idx,key,st_data(.,"deaths"),K)
    N=od_grid(idx,key,st_data(.,"sample"),K)
    E=od_grid(idx,key,st_data(.,"workers"),K)
    R=od_grid(idx,key,st_data(.,"recent"),K)
    place=st_data(panelsetup(idx,1)[.,1],"place")
    assert(min(E)>=0 & min(R-E)>=0 & sum((E:>0):!=(N:>0))==0)
    none=J(0,0,.)
    Alt=none
    if(replicate) {
        yes=selectindex(key:>=3)
        Alt=od_grid(idx[yes],key[yes]:-2,st_data(yes,tokens(st_local("rvlist"))),2)
        if(rows(Alt)<rows(D)) Alt=Alt\J(rows(D)-rows(Alt),160,0)
    }
    if(pair | design==2 | design==4 | design==5) {
        for(j=1+pair;j<=2;j++) {
            year=2022+j
            cols2=(2*j-1,2*j)
            for(survey=0;survey<=1;survey++) {
                if(survey & !pair & design!=4) continue
                cutoff=1+10*survey
                if(pair) valid=rowmin(N[.,3..4]):>=cutoff
                else valid=rowmin(N):>=cutoff
                ok=valid :& (rowsum(D[.,cols2]):>0)
                header=(1+2*pair,contrast,design,year,1,cutoff)
                if(replicate & j==2 & survey==0) {
                    od_model(out,header,ok,D[.,cols2],E[.,cols2],place,totals[j],1+5*pair,Alt)
                }
                else od_model(out,header,ok,D[.,cols2],E[.,cols2],place,totals[j],1+5*pair,none)
                if((pair | design==4) & !survey) {
                    header[5]=2
                    od_model(out,header,ok,D[.,cols2],R[.,cols2],place,totals[j],1+5*pair,none)
                }
            }
        }
    }
    if(pair | design==5) return
    have=(D[.,1]+D[.,2]:>0) :& (D[.,3]+D[.,4]:>0) :& (D[.,1]+D[.,3]:>0) :& (D[.,2]+D[.,4]:>0)
    header=(2,contrast,design,2024,1,1)
    od_model(out,header,have :& (rowmin(E):>0),D,E,place,sum(totals),1,none)
    if(design==4) {
        header[5]=2
        od_model(out,header,have :& (rowmin(R):>0),D,R,place,sum(totals),1,none)
        header[5]=1
        header[6]=11
        ok=have :& (rowmin(N):>=11)
        od_model(out,header,ok,D,E,place,sum(totals),1,none)
        header[5]=3
        od_model(out,header,ok,D,J(rows(D),4,1),place,sum(totals),1,none)
    }
}
end
