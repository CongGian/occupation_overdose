version 17
mata:
mata set matalnum on
// Each row indexes a year, civilian job group and age-by-sex cell.
// Column 1 contains the estimate. Other columns omit one entry cohort throughout.
real matrix rotation_weights()
{
    real matrix x, E
    real scalar i, j, row, c, w, m
    x=st_data(.,("year","job","cell","month","mis","workers"))
    E=J(660,52,0)
    for (i=1; i<=rows(x); i++) {
        row=220*(x[i,1]-2023)+10*(x[i,2]-1)+x[i,3]+1
        m=12*(x[i,1]-2023)+x[i,4]
        w=x[i,6]/11
        E[row,1]=E[row,1]+w
        for (j=1; j<=8; j++) {
            c=m-(j-1)-8*(j>=5)
            E[row,c+16]=E[row,c+16]+w*(1-8*(j==x[i,5]))/7
        }
    }
    E[.,2..52]=E[.,2..52]:+E[.,1]
    assert(min(E)>0)
    return(E)
}

// G assigns a row to an age-sex-by-year cell. A is a binary job selector.
// L contains the derivative of log(rate) with respect to each death count.
void od_std_rates(real matrix E, real colvector y, real colvector A, real matrix G,
               real colvector w, real matrix R, real colvector L)
{
    real matrix D, H
    real scalar i
    D=quadcross(G,A,y)
    H=(w:*100000):/quadcross(G,A,E)
    R=J(3,cols(E),0)
    for (i=1;i<=3;i++) {
        idx=(10*i-9)..(10*i)
        R[i,.]=quadcross(D[idx,.],H[idx,.])
    }
    L=A:*(G*(H[.,1]:/(R[1,1]*J(10,1,1) \ R[2,1]*J(10,1,1) \ R[3,1]*J(10,1,1))))
}

// Return variance of each year's log rate from disjoint Poisson count cells.
real colvector od_pvar(real colvector y, real colvector L)
{
    return(rowsum(rowshape(y:*L:^2,3)))
}
real scalar od_vrot(real rowvector x)
{
    return((7/8)*sum((x[2..cols(x)]:-x[1]):^2))
}
real rowvector od_bounds(real scalar a, real scalar v, real scalar critical)
{
    real scalar q
    q=critical*sqrt(v)
    return(exp(a:+(0,-q,q)))
}
real matrix od_yearly(real scalar id, real matrix R, real colvector V)
{
    real scalar i
    real matrix out
    out=J(0,5,.)
    for(i=1;i<=3;i++) out=out\(2022+i,id,od_bounds(ln(R[i,1]),V[i]+od_vrot(ln(R[i,.])),1.96))
    return(out)
}
// Reproduce the paper's rounded 1.96 for levels and classification comparisons.
// Cause and sex checks use the exact normal quantile.
real matrix od_differences(real scalar id, real matrix RR, real colvector V)
{
    real matrix out
    real scalar i, j, k
    real rowvector h
    out=J(0,8,.)
    for(k=1;k<=3;k++) {
        i=(1,2,1)[k]
        j=(2,3,3)[k]
        h=ln(RR[j,.]:/RR[i,.])
        out=out\(id,2022+i,2022+j,RR[i,1],RR[j,1],100*(od_bounds(h[1],V[i]+V[j]+od_vrot(h), (id<=5 | id==11 ? 1.96 : invnormal(.975))):-1))
    }
    return(out)
}
real matrix od_quickrr(real colvector e, real colvector y, real colvector a,
                    real colvector b, real matrix G, real colvector w)
{
    real matrix r0,r1
    real colvector l0,l1
    od_std_rates(e,y,a,G,w,r1,l1)
    od_std_rates(e,y,b,G,w,r0,l0)
    return(r1:/r0)
}
real colvector od_pc_change(real colvector r)
{
    return(100*(r[(2,3,3),1]:/r[(1,2,1),1]:-1))
}
void analyze_us(real matrix E)
{
    real matrix G, Lvl, Effects, R1, R0, RR, Main, Gap, Abs, Om, Sens
    real colvector age, job, six, low, y, A, B, T, w, z, s, L1, L0, L, V, LM, VM, v
    real scalar i, j, k, m, q
    y=st_data(.,"overdose")
    job=st_data(.,"job")
    six=st_data(.,"six")
    low=st_data(.,"lower")
    age=st_data(.,"cell")
    z=10*(st_data(.,"year"):-2023)+age:+1
    G=J(rows(z),30,0)
    for(i=1;i<=30;i++) G[.,i]=(z:==i)
    assert(min(rowsum(G))==1 & max(rowsum(G))==1)
    w=quadcross(G[.,1..10],E[.,1])
    w=J(3,1,1)#(w/sum(w))
    Lvl=J(0,5,.)
    for (m=1;m<=22;m++) {
        A=(job:==m)
        assert(min(rowsum(rowshape(A:*y,3)))>10)
        od_std_rates(E,y,A,G,w,R1,L1)
        Lvl=Lvl\od_yearly(m,R1,od_pvar(y,L1))
    }
    Effects=J(0,8,.)
    for (m=1;m<=10;m++) {
        T=y
        A=six
        B=1:-six
        s=w
        if(m==2) {
            A=low
            B=1:-low
        }
        if(m>=3 & m<=5) {
            B=(1:-six):*(1:-low)
            if(m==3) A=six:*low
            if(m==4) A=six:*(1:-low)
            if(m==5) A=low:*(1:-six)
        }
        if(m==6) T=st_data(.,"t404")
        if(m==7) T=st_data(.,"without")
        if(m==8 | m==9) {
            s=w:*((mod((0::29),10):>=5):==(m==9))
            s=3*s/sum(s)
        }
        if(m==10) T=st_data(.,"othercause")
        assert(max(A:*B)==0)
        assert(min(rowsum(rowshape((s[z]:>0):*A:*T,3)))>10)
        assert(min(rowsum(rowshape((s[z]:>0):*B:*T,3)))>10)
        od_std_rates(E,T,A,G,s,R1,L1)
        od_std_rates(E,T,B,G,s,R0,L0)
        RR=R1:/R0
        L=L1-L0
        V=od_pvar(T,L)
        Effects=Effects\od_differences(m,RR,V)
        if(m==1) {
            // The secondary outcome table used the exact normal quantile for all rows.
            Effects=Effects\od_differences(13,RR,V)
            Main=RR
            LM=L
            VM=V
            Lvl=Lvl\od_yearly(23,R1,od_pvar(T,L1))\od_yearly(24,R0,od_pvar(T,L0))\od_yearly(25,RR,V)
            Gap=R1-R0
            v=od_pvar(T,L1:*(G*(R1[.,1]#J(10,1,1)))-L0:*(G*(R0[.,1]#J(10,1,1))))
            Abs=J(0,7,.)
            for(k=1;k<=3;k++){
                i=(1,2,1)[k]
                j=(2,3,3)[k]
                q=invnormal(.975)*sqrt(v[i]+v[j]+od_vrot(Gap[j,.]-Gap[i,.]))
                Abs=Abs\(2022+i,2022+j,Gap[i,1],Gap[j,1],(Gap[j,1]-Gap[i,1]):+(0,-q,q))
            }
        }
        // Classifications share deaths. Mutually exclusive causes only share employment.
        if(m==2) Effects=Effects\od_differences(11,Main:/RR,od_pvar(y,LM-L))
        if(m==10) Effects=Effects\od_differences(12,Main:/RR,VM+V)
    }
    Om=J(3,22,.)
    for (i=1;i<=22;i++) {
        A=(job:!=i)
        Om[.,i]=od_pc_change(od_quickrr(E[.,1],y,six:*A,(1:-six):*A,G,w))
    }
    Sens=(Abs,od_pc_change(od_quickrr(J(3,1,1)#E[1..220,1],y,six,1:-six,G,w)),rowmin(Om),rowmax(Om))
    for(j=1;j<=2;j++) {
        s=st_data(.,("acs","recent")[j])
        s[441..660]=E[441..660,1]
        v=od_pc_change(od_quickrr(s,y,six,1:-six,G,w))
        Sens=(Sens,(v[1]\ .\ .))
    }
    st_matrix("rates_us",Lvl)
    st_matrix("changes_us",Effects)
    st_matrix("sensitivity_us",Sens)
}
end
