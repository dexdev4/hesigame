// The ten bosses added to the original four, in the garage designer's spec language (see more_cars.js): each drawn after one
// real car (the first name in `cues`) at its real length, width, height, wheelbase and wheel size, with its own interior.
// tools/garage/designer.js puts this into the page's code after more_cars.js, before the interiors are given out.

/* ============ OVERDRIVE — 90s twin-turbo coupe ============ */
CARS.push({
  id:'overdrive',name:'Overdrive',short:'Overdrive',group:'Bosses',boss:true,tag:'Boss · $5,500',paint:'#d8d4c8',metallic:false,
  blurb:'A 90s twin-turbo legend with a hoop wing. Lag, then a wall of boost.',
  cues:'Toyota Supra RZ (A80) · Mazda RX-7 (FD) · Nissan 300ZX',
  notes:['The real size: 4.52 m long on a 2.55 m wheelbase, 1.81 m wide and only 1.28 m tall, on 17-inch wheels.','A long, round nose with slim triple-projector headlamps and a wide mouth below, and a bubble roof.','The hoop wing standing tall over the boot, round tail lamps in a smoked bar and one big exhaust.'],
  stats:[['Accel',7.8,11],['Top',63,81],['Grip',10.6,14],['Brake',10.4,13]],
  body:{L:4.52,
    top:[[0,.56],[.04,.64],[.15,.7],[.5,.755],[.95,.8],[1.35,.85],[1.55,.88],[2.4,.92],[3.4,.955],[3.95,.98],[4.3,.99],[4.46,.985],[4.5,.96],[4.52,.91]],
    width:[[0,.78],[.12,.85],[.5,.89],[.95,.905],[1.7,.895],[2.6,.89],[3.5,.905],[4.05,.89],[4.52,.83]],
    clr:[[0,.24],[.3,.15],[.95,.13],[3.5,.13],[4.15,.2],[4.52,.32]],
    nU:[[0,3.2],[.5,3.8],[.95,4.4],[1.8,3.8],[3.5,4],[4.52,3.4]],nL:2.8,tuck:.9,tumble:.07,hc:[[0,.58],[.95,.66],[1.8,.56],[3.5,.64],[4.52,.6]],
    capF:.18,capR:.12,capTopK:.5,capBotK:.5,archGap:.035,archDrop:.025,flare:[.012,.018]},
  wheels:{xF:.95,xR:3.5,rF:.315,rR:.322,rimF:.2159,rimR:.2159,twF:.235,twR:.255,zF:.765,zR:.765,steer:.22,
    rimStyle:{style:'spoke',n:5,w0:.03,w1:.04,conc:.035,twist:.12}},
  cabin:{pts:[[1.56,0],[1.86,1.03],[2.1,1.18],[2.4,1.255],[2.75,1.275],[3.05,1.26],[3.35,1.2],[3.65,1.1],[3.95,.99],[4.1,0]],
    wsTop:2.36,rwTop:3.2,bx:null,cx:[3.3,3.08],inset:.04,tumble:.17,n:3.6,pillar:.06,
    mats:{roof:'paint',a:'paint',c:'paint',b:'trim'}},
  mats:{rim:{c:'#c9ccd1',m:1,r:.22,cc:.6},caliper:{c:'#c62828',m:0,r:.35,cc:1}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.21-y,x-.4,4.2-x),X(.3-y,.35-x),X(.34-y,x-4.3)),-1];},
  seams:[seamX(1.6,.22,.86,-.12),seamX(2.98,.24,.9,.1),seamTop(.22,.6,.66),seamZ(.6,.22,1.5,.66),seamTop(3.98,.75,.9),seamZ(.72,3.98,4.5,.9)],
  extras(k){const L=k.L;
    // the mouth, the slim headlamps with three projectors each, fog lamps and indicators in the bumper corners
    k.F(pg([[-.5,.3],[.5,.3],[.56,.42],[.44,.48],[-.44,.48],[-.56,.42]],[.03,.03,.04,.03,.03,.04]),'grille',0,false);
    k.F(pg([[.36,.585],[.8,.6],[.84,.65],[.42,.64]],[.012,.03,.02,.012]),'hl');
    for(const u of [.47,.58,.69])k.F(el(u,.618,.022),'proj',1);
    k.F(rr(.73,.4,.1,.035,.012),'amber');
    k.F(el(.7,.33,.03),'warm',1);
    // the front plate upright on the bumper's face (on the grille: a layer over it), not round under the chin
    k.F(rr(0,.37,.46,.1,.008),'plate',1,false);
    // the hoop wing: two tall uprights on the boot lid and a wing between them, higher than the roof's back
    {const x=4.18,y=k.topY(x);
      for(const z of [-.66,.66])k.add(k.rbox('paint',[x,y+.13,z],[.055,.14,.02],.3,M3.rz(.12)));
      k.wing('paint',x-.13,y+.28,.76,.3,.11,.06);}
    // a smoked bar across the tail with two round lamps each side
    k.R(rr(0,.8,1.46,.11,.03),'tl',0,false);
    for(const u of [.38,.6]){k.R(el(u,.8,.046),'tlGlow',1);k.R(el(u,.8,.028),'tl',2);}
    k.R(rr(.16,.8,.1,.04,.01),'rev',1);
    k.R(rr(0,.58,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.34,1.3,.06,.02),'trim',0,false);
    k.exhaust(-.52,.3,.055,.12);
    k.handle(2.7);
    k.mirrorPart(1.85,.92,'paint');
    k.wipers();
  }
});

/* ============ RISING SUN — the twin-turbo AWD supercar killer ============ */
CARS.push({
  id:'risingsun',name:'Rising Sun',short:'Rising Sun',group:'Bosses',boss:true,tag:'Boss · $11,000',paint:'#4a4f57',metallic:true,
  blurb:'A heavy four-seat coupe that launches like it is fired: twin turbos, four-wheel drive, no mercy.',
  cues:'Nissan GT-R (R35) · Porsche 911 Turbo · Acura NSX',
  notes:['At the real size: 4.71 m long on a 2.78 m wheelbase, 1.9 m wide and 1.37 m tall, on 20-inch wheels.','A big trapezoid mouth with a chrome surround, boomerang headlamps and gills in the front wings.','Four round tail lamps, four round exhausts in a dark diffuser and a wing on the boot lid.'],
  stats:[['Accel',9.6,11],['Top',68,81],['Grip',12,14],['Brake',12,13]],
  body:{L:4.71,
    top:[[0,.62],[.05,.72],[.2,.79],[.6,.85],[.93,.87],[1.3,.88],[1.62,.905],[2.5,.94],[3.6,.99],[4.1,1.03],[4.45,1.055],[4.62,1.06],[4.68,1.04],[4.71,.98]],
    width:[[0,.82],[.12,.89],[.5,.93],[.93,.945],[1.6,.935],[2.6,.93],[3.71,.948],[4.3,.935],[4.71,.87]],
    clr:[[0,.26],[.3,.15],[.93,.13],[3.71,.13],[4.4,.22],[4.71,.34]],
    nU:[[0,4],[.93,5],[1.8,4.4],[3.71,4.6],[4.71,4]],nL:3,tuck:.9,tumble:.05,hc:[[0,.62],[.93,.72],[1.8,.6],[3.71,.7],[4.71,.62]],
    capF:.09,capR:.08,capTopK:.5,capBotK:.5,archGap:.04,archDrop:.03,flare:[.015,.02]},
  wheels:{xF:.93,xR:3.71,rF:.355,rR:.355,rimF:.254,rimR:.254,twF:.255,twR:.285,zF:.795,zR:.8,steer:.22,
    rimStyle:{style:'spoke',n:6,w0:.022,w1:.03,conc:.045}},
  cabin:{pts:[[1.62,0],[1.95,1.1],[2.2,1.27],[2.5,1.35],[2.85,1.37],[3.25,1.365],[3.6,1.32],[3.9,1.2],[4.12,1.08],[4.3,0]],
    wsTop:2.48,rwTop:3.62,bx:3.4,bw:.06,cx:[3.92,3.66],inset:.03,tumble:.14,n:4.3,pillar:.055,
    mats:{roof:'paint',a:'paint',c:'paint',b:'trim'}},
  mats:{rim:{c:'#2b2d31',m:.9,r:.25,cc:.8},caliper:{c:'#e3e6ea',m:.6,r:.3,cc:.6}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.23-y,x-.4,4.35-x),X(.33-y,.42-x),X(.4-y,x-4.3)),-1];},
  seams:[seamX(1.68,.24,.92,-.1),seamX(3.3,.26,.96,.05),seamTop(.2,.64,.7),seamZ(.64,.2,1.6,.7),seamTop(4.2,.75,.9),seamZ(.72,4.2,4.7,.9)],
  extras(k){const L=k.L;
    k.F(pg([[-.42,.34],[.42,.34],[.54,.6],[-.54,.6]],[.03,.03,.04,.04]),'chrome',0,false);
    k.F(pg([[-.39,.36],[.39,.36],[.5,.58],[-.5,.58]],[.025,.025,.035,.035]),'grille',1,false);
    k.F(pg([[.56,.3],[.82,.32],[.84,.48],[.6,.46]],[.02,.03,.03,.02]),'grille');
    k.F(pg([[.55,.6],[.86,.635],[.89,.72],[.66,.7],[.58,.66]],[.012,.03,.02,.012,.01]),'hl');
    k.F(pg([[.6,.65],[.85,.66],[.86,.672],[.61,.662]],.004),'drl',1);
    k.F(pg([[.82,.66],[.86,.664],[.875,.705],[.85,.703]],.003),'drl',1);
    k.F(el(.66,.67,.024),'proj',1);k.F(el(.74,.676,.024),'proj',1);
    // the front plate upright on the bumper's face (on the grille: a layer over it), not round under the chin
    k.F(rr(0,.39,.5,.11,.008),'plate',2,false);
    // gills behind the front wheels
    for(let i=0;i<3;i++)k.S(pg([[1.36+i*.045,.56],[1.38+i*.045,.56],[1.41+i*.045,.72],[1.39+i*.045,.72]],.004),'vent');
    // four round tail lamps, four exhausts, a wing on the boot lid
    for(const u of [.46,.7]){k.R(el(u,.875,.072),'tl');k.R(el(u,.875,.058),'tlGlow',1);k.R(el(u,.875,.036),'tl',2);}
    k.R(rr(0,.64,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.38,1.4,.12,.03),'trim',0,false);
    for(const z of [-.62,-.48,.48,.62])k.exhaust(z,.34,.044,.12);
    k.diffuser([-.36,-.12,.12,.36],.42,.05,'trim');
    {const x=4.44,y=k.topY(x);for(const z of [-.62,.62])k.add(k.rbox('paint',[x+.02,y+.05,z],[.05,.05,.012],.3));
      k.wing('paint',x-.1,y+.1,.72,.24,.09,.06);}
    k.handle(2.65);
    k.mirrorPart(1.9,.98,'paint');
    k.wipers();
  }
});

/* ============ BLACK ICE — the super-estate ============ */
CARS.push({
  id:'blackice',name:'Black Ice',short:'Black Ice',group:'Bosses',boss:true,tag:'Boss · $7,000',paint:'#16181c',metallic:true,
  blurb:'An estate car with a twin-turbo V8: room for the family and the speed of a supercar.',
  cues:'Audi RS6 Avant (C8) · Mercedes-AMG E63 S Estate · BMW M5 Touring',
  notes:['At the real size: 5.0 m long on a 2.93 m wheelbase, 1.95 m wide and 1.46 m tall, on 22-inch wheels.','A wide black honeycomb grille, slim laser headlamps, and blistered arches over the wheels front and rear.','A long roof with black rails and a spoiler over the tailgate, a light bar across it and two big oval exhausts.'],
  stats:[['Accel',8.2,11],['Top',64.5,81],['Grip',10.9,14],['Brake',11,13]],
  body:{L:4.995,
    top:[[0,.66],[.06,.75],[.25,.82],[.6,.87],[.98,.9],[1.4,.9],[1.72,.91],[2.6,.935],[3.6,.96],[4.4,.985],[4.85,.99],[4.95,.97],[4.995,.92]],
    width:[[0,.82],[.15,.9],[.5,.95],[.98,.985],[1.6,.96],[2.7,.945],[3.91,.985],[4.5,.96],[4.995,.88]],
    clr:[[0,.25],[.3,.16],[.98,.14],[3.9,.14],[4.6,.22],[4.995,.33]],
    nU:[[0,4],[.98,5.4],[1.9,4.4],[3.9,5],[4.995,4.2]],nL:3,tuck:.9,tumble:.05,hc:[[0,.6],[.98,.72],[1.9,.6],[3.9,.7],[4.995,.62]],
    capF:.1,capR:.07,capTopK:.5,capBotK:.5,archGap:.04,archDrop:.03,flare:[.01,.012]},
  wheels:{xF:.98,xR:3.908,rF:.365,rR:.365,rimF:.2794,rimR:.2794,twF:.285,twR:.285,zF:.82,zR:.815,steer:.22,
    rimStyle:{style:'split',n:5,w0:.024,w1:.03,sepH:.03,sepR:.12,conc:.045}},
  cabin:{pts:[[1.72,0],[2.02,1.1],[2.3,1.3],[2.6,1.42],[3.0,1.46],[3.6,1.46],[4.2,1.445],[4.6,1.405],[4.82,1.31],[4.92,1.13],[4.97,0]],
    wsTop:2.58,rwTop:4.62,bx:3.05,bw:.08,cx:[4.56,4.46],inset:.03,tumble:.12,n:4.6,pillar:.055,pillarR:.16,
    mats:{roof:'paint',a:'trim',c:'paint',b:'trim'}},
  mats:{rim:{c:'#2a2c30',m:.9,r:.25,cc:.8},caliper:{c:'#c8102e',m:0,r:.35,cc:1}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.24-y,x-.4,4.6-x),X(.34-y,.42-x),X(.4-y,x-4.6)),-1];},
  seams:[seamX(1.76,.25,.92,-.1),seamX(3.03,.25,.95,0),seamX(4.0,.4,.97,.15),seamTop(.2,.64,.72),seamZ(.64,.2,1.68,.72)],
  extras(k){const L=k.L;
    k.F(pg([[-.36,.3],[.36,.3],[.46,.42],[.42,.66],[-.42,.66],[-.46,.42]],[.04,.04,.03,.03,.03,.03]),'grille',0,false);
    k.F(pg([[.52,.28],[.84,.3],[.86,.47],[.56,.45]],[.03,.04,.03,.03]),'grille');
    k.F(rr(0,.24,1.1,.02,.008),'gloss',0,false);
    k.F(pg([[.5,.665],[.88,.685],[.9,.745],[.55,.728]],[.012,.03,.02,.012]),'hl');
    k.F(pg([[.54,.712],[.88,.722],[.89,.734],[.55,.724]],.004),'drl',1);
    for(const u of [.62,.69,.76])k.F(rr(u,.695,.04,.012,.004),'proj',1);
    // the front plate upright on the bumper's face (on the grille: a layer over it), not round under the chin
    k.F(rr(0,.375,.5,.11,.008),'plate',1,false);
    // light bar across the tailgate, a dark diffuser and two big exhausts
    k.R(pg([[-.8,.84],[.8,.84],[.82,.9],[-.82,.9]],.012),'tl',0,false);
    k.R(rr(0,.87,1.56,.012,.004),'tlGlow',1,false);
    k.R(pg([[.52,.85],[.8,.85],[.8,.89],[.54,.89]],.006),'tlGlow',1);
    k.R(rr(0,.64,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.36,1.5,.14,.03),'trim',0,false);
    for(const z of [-.62,.62])k.exhaust(z,.33,.06,.12);
    k.diffuser([-.3,-.1,.1,.3],.45,.05,'trim');
    {const x=4.84,y=k.roofY(x);k.add(extrude('trim',[[0,0],[.15,-.03],[.2,.01],[.03,.03]],-.66,.66,false).xf(M3.I(),[x,y-.014,0]));}
    for(const z of [-.55,.55]){const x0=2.7,x1=4.6;k.add(k.rbox('trim',[(x0+x1)/2,k.roofY((x0+x1)/2)+.013,z],[(x1-x0)/2,.011,.016],.3));
      for(const x of [x0+.05,x1-.05])k.add(k.rbox('trim',[x,k.roofY(x)+.016,z],[.04,.02,.02],.3));}
    k.handle(2.75);k.handle(3.85);
    k.mirrorPart(1.98,1.0,'trim','trim',[.09,.06,.12]);
    k.wipers();
  }
});

/* ============ KINGPIN — the super-SUV ============ */
CARS.push({
  id:'kingpin',name:'Kingpin',short:'Kingpin',group:'Bosses',boss:true,tag:'Boss · $13,000',paint:'#e8b10f',metallic:true,
  blurb:'Two and a half tonnes of SUV doing supercar speeds. It owns the fast lane and knows it.',
  cues:'Lamborghini Urus · Aston Martin DBX707 · Porsche Cayenne Turbo GT',
  notes:['At the real size: 5.11 m long on a 3.0 m wheelbase, 2.02 m wide and 1.64 m tall, on 23-inch wheels.','Y-shaped running lights, a vast hexagon intake in the bumper and black cladding round the arches.','A coupe-style roof falling to a spoiler, Y tail lamps joined by a light bar and four exhausts.'],
  stats:[['Accel',9.2,11],['Top',70,81],['Grip',11.6,14],['Brake',11.8,13]],
  body:{L:5.112,
    top:[[0,.74],[.06,.86],[.3,.92],[1.0,.98],[1.6,1.03],[1.85,1.06],[3.0,1.08],[4.2,1.1],[4.85,1.12],[5.05,1.1],[5.112,1.04]],
    width:[[0,.88],[.15,.95],[.5,.98],[1.03,1.0],[1.8,.985],[3,.975],[4.03,1.005],[4.6,.985],[5.112,.92]],
    clr:[[0,.34],[.35,.22],[1.03,.2],[4.03,.2],[4.7,.28],[5.112,.4]],
    nU:[[0,4.2],[1.03,5.2],[2.2,4.4],[4.03,5],[5.112,4.2]],nL:3,tuck:.92,tumble:.04,hc:[[0,.6],[1.03,.7],[2.2,.6],[4.03,.68],[5.112,.62]],
    capF:.1,capR:.08,capTopK:.5,capBotK:.5,archGap:.05,archDrop:.04,flare:[.02,.025]},
  wheels:{xF:1.03,xR:4.033,rF:.39,rR:.395,rimF:.2921,rimR:.2921,twF:.285,twR:.315,zF:.85,zR:.835,steer:.2,
    rimStyle:{style:'spoke',n:5,w0:.03,w1:.038,conc:.04,twist:.22}},
  cabin:{pts:[[1.85,0],[2.2,1.32],[2.5,1.52],[2.85,1.62],[3.3,1.638],[3.85,1.62],[4.3,1.56],[4.6,1.46],[4.8,1.32],[4.93,0]],
    wsTop:2.78,rwTop:4.32,bx:3.42,bw:.08,cx:[4.5,4.34],inset:.03,tumble:.12,n:4.6,pillar:.055,pillarR:.14,
    mats:{roof:'paint',a:'trim',c:'paint',b:'trim'}},
  archTrim:.06,
  mats:{rim:{c:'#16171a',m:.7,r:.2,cc:1},caliper:{c:'#e8b10f',m:0,r:.35,cc:1}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.42-y,x-.25,4.85-x),X(.5-y,.35-x),X(.55-y,x-4.8)),-1];},
  seams:[seamX(1.9,.44,1.05,-.12),seamX(3.4,.44,1.08,0),seamX(4.3,.44,1.1,.15),seamTop(.25,.72,.9),seamZ(.72,.25,1.8,.9)],
  extras(k){const L=k.L;
    // the hexagon intake across the bumper, two side intakes, the slim headlamps with a Y of light in each
    k.F(pg([[-.5,.38],[.5,.38],[.6,.5],[.5,.66],[-.5,.66],[-.6,.5]],[.03,.03,.03,.03,.03,.03]),'grille',0,false);
    k.F(pg([[.66,.36],[.92,.38],[.94,.62],[.7,.58]],[.03,.04,.03,.03]),'grille');
    k.F(rr(0,.33,1.5,.03,.01),'gloss',0,false);
    k.F(pg([[.5,.78],[.9,.8],[.92,.86],[.56,.85]],[.012,.03,.02,.012]),'hl');
    k.F(pg([[.58,.818],[.86,.828],[.87,.838],[.59,.828]],.003),'drl',1);
    k.F(pg([[.7,.823],[.76,.79],[.775,.796],[.715,.83]],.003),'drl',1);
    k.F(el(.62,.83,.02),'proj',1);k.F(el(.8,.835,.02),'proj',1);
    k.F(rr(0,.7,.5,.11,.008),'plate',0,false);
    k.T(pg([[.6,.18],[1.0,.2],[1.0,.24],[.6,.22]],.01),'vent');
    // Y tail lamps joined by a bar, four exhausts, the spoiler at the roof's end
    k.R(pg([[.46,.9],[.84,.92],[.85,1.0],[.5,.99]],.012),'tl');
    k.R(rr(0,.96,1.5,.022,.006),'tlGlow',1,false);
    k.R(pg([[.56,.955],[.83,.93],[.835,.94],[.57,.965]],.003),'tlGlow',1);
    k.R(pg([[.68,.945],[.75,.99],[.74,.996],[.67,.952]],.003),'tlGlow',1);
    k.R(rr(0,.78,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.46,1.6,.16,.03),'trim',0,false);
    for(const z of [-.64,-.5,.5,.64])k.exhaust(z,.43,.042,.12);
    {const x=4.8,y=k.roofY(x);k.add(extrude('paint',[[0,0],[.16,-.03],[.21,.012],[.03,.03]],-.7,.7,false).xf(M3.I(),[x,y-.014,0]));}
    k.handle(2.95,'trim',.13);k.handle(4.05,'trim',.13);
    k.mirrorPart(2.12,1.12,'paint','trim',[.095,.065,.125]);
    k.wipers();
  }
});

/* ============ WIDOWMAKER — the rear-engined track weapon ============ */
CARS.push({
  id:'widowmaker',name:'Widowmaker',short:'Widowmaker',group:'Bosses',boss:true,tag:'Boss · $24,000',paint:'#f2f2ee',metallic:false,
  blurb:'A rear-engined road racer with a wing as tall as the roof. Brakes later and turns sharper than anything.',
  cues:'Porsche 911 GT3 RS (992) · Porsche 911 GT2 RS · Mercedes-AMG GT R',
  notes:['At the real size: 4.57 m long on a 2.46 m wheelbase, 1.9 m wide and 1.32 m tall, on 20 and 21-inch wheels.','Round headlamps standing on the front wings, with four points of light in each, and big vents in the bonnet and over the front wheels.','A swan-neck wing higher than the roof, a light bar across the tail and two exhausts in the middle.'],
  stats:[['Accel',9.9,11],['Top',74,81],['Grip',13.8,14],['Brake',13.2,13]],
  body:{L:4.572,
    top:[[0,.62],[.05,.7],[.3,.78],[.7,.84],[.97,.87],[1.3,.86],[1.55,.86],[2.5,.9],[3.3,.93],[3.9,.95],[4.3,.945],[4.5,.92],[4.572,.86]],
    width:[[0,.8],[.15,.88],[.5,.93],[.97,.948],[1.6,.92],[2.5,.915],[3.43,.952],[4.0,.94],[4.572,.88]],
    clr:[[0,.24],[.35,.13],[.97,.12],[3.43,.12],[4.1,.2],[4.572,.33]],
    nU:[[0,3.4],[.97,4.2],[1.8,3.6],[3.43,4.4],[4.572,3.6]],nL:2.8,tuck:.9,tumble:.07,hc:[[0,.56],[.97,.62],[1.8,.55],[3.43,.66],[4.572,.6]],
    capF:.2,capR:.12,capTopK:.5,capBotK:.5,archGap:.035,archDrop:.025,flare:[.01,.03]},
  wheels:{xF:.97,xR:3.427,rF:.35,rR:.367,rimF:.254,rimR:.2667,twF:.275,twR:.335,zF:.79,zR:.77,steer:.22,
    rimStyle:{style:'split',n:10,w0:.014,w1:.02,sepH:.02,sepR:.1,conc:.05}},
  cabin:{pts:[[1.55,0],[1.85,1.05],[2.1,1.24],[2.4,1.315],[2.7,1.322],[3.0,1.29],[3.3,1.21],[3.6,1.11],[3.9,1.0],[4.15,0]],
    wsTop:2.33,rwTop:3.05,bx:null,cx:[3.3,3.06],inset:.035,tumble:.17,n:3.8,pillar:.06,
    mats:{roof:'trim',a:'paint',c:'paint',b:'trim'}},
  cabinTrimMat:'carbon',
  mats:{rim:{c:'#1a1b1e',m:.8,r:.22,cc:1},caliper:{c:'#f5c400',m:0,r:.3,cc:1}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.2-y,x-.4,4.2-x),X(.32-y,.32-x),X(.36-y,x-4.3)),-1];},
  seams:[seamX(1.58,.22,.84,-.15),seamX(3.0,.24,.88,.15),seamTop(.25,.55,.6),seamZ(.55,.25,1.5,.6)],
  extras(k){const L=k.L;
    // round headlamps in the fronts of the wings, facing forward, with four points of light in each
    const hv=.635;
    k.F(el(.62,hv,.085,.075),'hlChrome',0,true);k.F(el(.62,hv,.072,.064),'hl',1,true);
    for(const [du,dv] of [[-.032,.022],[.032,.022],[-.032,-.02],[.032,-.02]])k.F(rr(.62+du,hv+dv,.026,.01,.004),'drl',2,true);
    k.F(el(.62,hv,.022),'proj',2,true);
    // three intakes in the bumper, vents in the bonnet and over the front wheels
    k.F(pg([[-.36,.24],[.36,.24],[.4,.42],[-.4,.42]],[.03,.03,.04,.04]),'grille',0,false);
    k.F(pg([[.5,.22],[.8,.24],[.8,.42],[.54,.42]],[.03,.04,.03,.03]),'grille');
    k.F(rr(0,.19,1.2,.02,.008),'carbon',0,false);
    k.F(rr(0,.48,.4,.09,.008),'plate',0,false);
    k.T(pg([[.55,.12],[.9,.14],[.9,.32],[.55,.3]],.03),'vent');
    k.T(pg([[.82,.7],[1.12,.7],[1.12,.86],[.82,.86]],.02),'vent',0);
    // the wing: two necks from the engine lid up to a wing over the roof line
    {const x=4.05,y=k.topY(x),yw=1.4;
      for(const z of [-.32,.32])k.add(k.rbox('carbon',[x+.02,(y+yw)/2,z],[.05,(yw-y)/2,.012],.25,M3.rz(-.18)));
      k.wing('carbon',x-.22,yw,.84,.4,.1,.05);
      for(const z of [-.84,.84])k.add(k.rbox('carbon',[x-.02,yw+.02,z],[.22,.07,.006],.2));}
    for(let i=0;i<8;i++){const x=3.92+i*.06,y=k.topY(x);k.add(k.rbox('trim',[x,y+.008,0],[.018,.006,.36],.25));}
    // the light bar across the tail, two exhausts in the middle
    k.R(rr(0,.86,1.66,.05,.012),'tl',0,false);
    k.R(rr(0,.865,1.62,.012,.004),'tlGlow',1,false);
    k.R(rr(.72,.86,.12,.03,.006),'tlGlow',1);
    k.R(rr(0,.56,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.36,1.5,.12,.03),'carbon',0,false);
    for(const z of [-.09,.09])k.exhaust(z,.36,.05,.12);
    k.diffuser([-.5,-.25,.25,.5],.5,.06,'carbon');
    k.handle(2.65,'trim',.1);
    k.mirrorPart(1.86,.86,'carbon','carbon',[.07,.045,.09]);
    k.wipers();
  }
});

/* ============ KNIGHTFALL — the V12 grand tourer ============ */
CARS.push({
  id:'knightfall',name:'Knightfall',short:'Knightfall',group:'Bosses',boss:true,tag:'Boss · $16,500',paint:'#1d3b2f',metallic:true,
  blurb:'A twin-turbo V12 grand tourer: impeccable manners, a very fast temper.',
  cues:'Aston Martin DBS Superleggera · Bentley Continental GT Speed · Ferrari 812',
  notes:['At the real size: 4.71 m long on a 2.81 m wheelbase, 1.97 m wide and 1.28 m tall, on 21-inch wheels.','A huge slatted grille, slim swept headlamps, a carbon roof and a curving vent behind each front wheel.','A ducktail with a thin blade of light across it, and four exhausts in a carbon diffuser.'],
  stats:[['Accel',9.4,11],['Top',74,81],['Grip',11.8,14],['Brake',12,13]],
  body:{L:4.712,
    top:[[0,.64],[.05,.72],[.25,.8],[.6,.86],[.92,.89],[1.3,.88],[1.6,.88],[1.9,.89],[2.7,.91],[3.6,.94],[4.2,.97],[4.55,.99],[4.66,.985],[4.712,.94]],
    width:[[0,.8],[.15,.88],[.5,.94],[.92,.965],[1.7,.955],[2.7,.94],[3.73,.984],[4.3,.97],[4.712,.88]],
    clr:[[0,.24],[.3,.14],[.92,.12],[3.73,.12],[4.4,.2],[4.712,.32]],
    nU:[[0,3.6],[.92,4.6],[1.9,4],[3.73,4.4],[4.712,3.6]],nL:2.8,tuck:.9,tumble:.06,hc:[[0,.58],[.92,.68],[1.9,.58],[3.73,.66],[4.712,.6]],
    capF:.14,capR:.1,capTopK:.5,capBotK:.5,archGap:.035,archDrop:.025,flare:[.015,.025]},
  wheels:{xF:.92,xR:3.725,rF:.36,rR:.358,rimF:.2667,rimR:.2667,twF:.265,twR:.305,zF:.815,zR:.815,steer:.22,
    rimStyle:{style:'split',n:5,w0:.026,w1:.032,sepH:.03,sepR:.12,twist:.15,conc:.045}},
  cabin:{pts:[[1.92,0],[2.22,1.05],[2.45,1.2],[2.75,1.27],[3.05,1.28],[3.35,1.26],[3.65,1.19],[3.95,1.09],[4.25,.99],[4.45,0]],
    wsTop:2.72,rwTop:3.55,bx:null,cx:[3.72,3.46],inset:.035,tumble:.16,n:3.9,pillar:.055,
    mats:{roof:'trim',a:'paint',c:'paint',b:'trim'}},
  cabinTrimMat:'carbon',cabinAccentMat:'chrome',
  mats:{rim:{c:'#2a2c30',m:.9,r:.22,cc:.8},caliper:{c:'#c8102e',m:0,r:.35,cc:1}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.21-y,x-.4,4.4-x),X(.3-y,.36-x),X(.34-y,x-4.4)),-1];},
  seams:[seamX(1.96,.22,.88,-.12),seamX(3.32,.24,.92,.12),seamTop(.18,.6,.68),seamZ(.6,.18,1.85,.68),seamTop(4.3,.72,.9),seamZ(.7,4.3,4.7,.9)],
  extras(k){const L=k.L;
    // the big grille with slats, the swept headlamps, vents in the bonnet
    k.F(pg([[-.4,.28],[.4,.28],[.5,.4],[.46,.6],[-.46,.6],[-.5,.4]],[.05,.05,.06,.05,.05,.06]),'chrome',0,false);
    k.F(pg([[-.38,.3],[.38,.3],[.48,.4],[.44,.58],[-.44,.58],[-.48,.4]],[.045,.045,.055,.045,.045,.055]),'slats',1,false);
    k.F(pg([[.56,.6],[.86,.62],[.89,.69],[.64,.67]],[.012,.03,.02,.012]),'hl');
    k.F(pg([[.6,.648],[.86,.656],[.87,.668],[.61,.66]],.003),'drl',1);
    k.F(el(.7,.645,.02),'proj',1);k.F(el(.78,.65,.02),'proj',1);
    k.F(pg([[.6,.22],[.84,.24],[.85,.36],[.62,.34]],.02),'grille');
    // the front plate upright on the bumper's face (on the grille: a layer over it), not round under the chin
    k.F(rr(0,.375,.46,.08,.008),'plate',2,false);
    k.T(pg([[.95,.22],[1.3,.25],[1.3,.32],[.95,.29]],.015),'vent');
    // the curling vent behind each front wheel, with a chrome strake across it
    k.S(pg([[1.28,.5],[1.52,.56],[1.56,.68],[1.34,.62]],[.03,.04,.03,.02]),'vent');
    k.S(pg([[1.3,.585],[1.55,.62],[1.55,.633],[1.3,.598]],.004),'chrome',1);
    // the ducktail with a thin blade of light, four exhausts
    k.R(pg([[-.88,.9],[.88,.9],[.9,.95],[-.9,.95]],.01),'tl',0,false);
    k.R(pg([[.3,.925],[.88,.915],[.885,.928],[.3,.938]],.003),'tlGlow',1);
    k.R(rr(0,.6,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.34,1.5,.12,.03),'carbon',0,false);
    for(const z of [-.56,-.43,.43,.56])k.exhaust(z,.31,.042,.12);
    k.diffuser([-.3,-.1,.1,.3],.5,.055,'carbon');
    k.handle(3.0,'chrome',.11);
    k.mirrorPart(2.18,.92,'carbon','carbon',[.08,.05,.1]);
    k.wipers();
  }
});

/* ============ SILVER ARROW — the front-engined track special ============ */
CARS.push({
  id:'silverarrow',name:'Silver Arrow',short:'Silver Arrow',group:'Bosses',boss:true,tag:'Boss · $21,000',paint:'#b9bec4',metallic:true,
  blurb:'A front-engined coupe with a race car\'s wings bolted on. A flat-plane V8 and grip for days.',
  cues:'Mercedes-AMG GT Black Series · Chevrolet Corvette C7 ZR1 · Dodge Viper ACR',
  notes:['At the real size: 4.55 m long on a 2.63 m wheelbase, 2.05 m wide and 1.29 m tall, on 19 and 20-inch wheels.','A tall grille of vertical chrome bars, a vented bonnet as long as the rest of the car, and a carbon splitter.','A two-tier carbon wing over the tail, slim tail lamps and four exhausts in a big diffuser.'],
  stats:[['Accel',9.8,11],['Top',75,81],['Grip',13.2,14],['Brake',12.6,13]],
  body:{L:4.546,
    top:[[0,.58],[.04,.66],[.2,.75],[.5,.82],[.89,.855],[1.3,.86],[1.6,.86],[1.95,.87],[2.6,.89],[3.4,.93],[3.95,.96],[4.35,.98],[4.5,.975],[4.546,.93]],
    width:[[0,.8],[.15,.9],[.5,.96],[.89,.995],[1.6,.97],[2.6,.96],[3.52,1.022],[4.1,1.0],[4.546,.9]],
    clr:[[0,.22],[.3,.13],[.89,.11],[3.52,.11],[4.2,.2],[4.546,.32]],
    nU:[[0,3.4],[.89,4.6],[2,3.8],[3.52,4.4],[4.546,3.6]],nL:2.8,tuck:.9,tumble:.06,hc:[[0,.56],[.89,.68],[2,.56],[3.52,.66],[4.546,.6]],
    capF:.16,capR:.1,capTopK:.5,capBotK:.5,archGap:.035,archDrop:.025,flare:[.025,.035]},
  wheels:{xF:.89,xR:3.52,rF:.341,rR:.354,rimF:.2413,rimR:.254,twF:.285,twR:.335,zF:.835,zR:.83,steer:.22,
    rimStyle:{style:'spoke',n:10,w0:.016,w1:.022,conc:.045}},
  cabin:{pts:[[1.98,0],[2.3,1.06],[2.55,1.21],[2.85,1.28],[3.15,1.286],[3.45,1.25],[3.75,1.15],[4.05,1.04],[4.32,.98],[4.45,0]],
    wsTop:2.8,rwTop:3.5,bx:null,cx:[3.66,3.42],inset:.035,tumble:.17,n:3.8,pillar:.06,
    mats:{roof:'trim',a:'paint',c:'paint',b:'trim'}},
  cabinTrimMat:'carbon',
  mats:{rim:{c:'#141518',m:.7,r:.22,cc:1},caliper:{c:'#f5c400',m:0,r:.3,cc:1}},
  mask:(p,n,api)=>{const [x,y]=p;
    return [-1,U(X(.2-y,x-.4,4.25-x),X(.3-y,.3-x),X(.35-y,x-4.3)),-1];},
  seams:[seamX(2.0,.22,.86,-.12),seamX(3.3,.24,.9,.12),seamTop(.18,.62,.66),seamZ(.62,.18,1.95,.66)],
  extras(k){const L=k.L;
    // the tall grille of vertical bars, the splitter, slim headlamps, the vented bonnet
    k.F(pg([[-.3,.28],[.3,.28],[.36,.42],[.32,.6],[-.32,.6],[-.36,.42]],[.04,.04,.05,.04,.04,.05]),'grille',0,false);
    for(let i=-6;i<=6;i++)k.F(rr(i*.048,.44,.011,.28,.004),'chrome',1,false);
    k.F(pg([[.5,.2],[.86,.22],[.88,.4],[.54,.38]],[.03,.04,.03,.03]),'grille');
    k.add(k.rbox('carbon',[.14,.135,0],[.12,.01,.8],.25));
    k.F(pg([[.48,.56],[.86,.6],[.9,.66],[.56,.63]],[.012,.03,.02,.012]),'hl');
    k.F(pg([[.52,.592],[.86,.616],[.87,.628],[.53,.604]],.003),'drl',1);
    k.F(el(.66,.605,.02),'proj',1);k.F(el(.76,.613,.02),'proj',1);
    // the front plate upright on the bumper's face (on the grille: a layer over it), not round under the chin
    k.F(rr(0,.345,.4,.08,.008),'plate',2,false);   // (under the round badge)
    k.T(pg([[.7,.12],[1.15,.14],[1.15,.36],[.7,.34]],.03),'vent');
    k.T(pg([[1.25,.5],[1.6,.5],[1.6,.62],[1.25,.62]],.02),'vent');
    // the two-tier wing on tall posts, slim tail lamps, four exhausts
    {const x=4.15,y=k.topY(x),yw=1.32;
      for(const z of [-.42,.42])k.add(k.rbox('carbon',[x+.04,(y+yw)/2,z],[.06,(yw-y)/2,.012],.25));
      k.wing('carbon',x-.22,yw,.9,.34,.1,.08);k.wing('carbon',x-.04,yw+.12,.88,.2,.1,.2);
      for(const z of [-.9,.9])k.add(k.rbox('carbon',[x-.05,yw+.06,z],[.22,.11,.006],.2));}
    k.R(pg([[.42,.84],[.9,.83],[.92,.9],[.46,.9]],.01),'tl');
    k.R(pg([[.46,.866],[.89,.857],[.9,.87],[.47,.879]],.003),'tlGlow',1);
    k.R(rr(0,.58,.5,.11,.008),'plate',0,false);
    k.R(rr(0,.36,1.6,.16,.03),'carbon',0,false);
    for(const z of [-.62,-.5,.5,.62])k.exhaust(z,.32,.044,.12);
    k.diffuser([-.6,-.35,-.12,.12,.35,.6],.6,.07,'carbon');
    k.handle(3.05,'trim',.1);
    k.mirrorPart(2.24,.9,'carbon','carbon',[.075,.045,.095]);
    k.wipers();
  }
});

/* ============ SIDEWINDER — the flat-plane mid-engine V8 ============ */
CARS.push({
  id:'sidewinder',name:'Sidewinder',short:'Sidewinder',group:'Bosses',boss:true,tag:'Boss · $27,000',paint:'#d4351c',metallic:true,
  blurb:'An American mid-engine supercar with a flat-plane V8 that screams to 8,600 rpm.',
  cues:'Chevrolet Corvette Z06 (C8) · Ford GT · Acura NSX Type S',
  notes:['At the real size: 4.69 m long on a 2.72 m wheelbase, 2.03 m wide and 1.24 m tall, on 20 and 21-inch wheels.','Sharp, angry headlamps, a black mouth with brake ducts either side and a huge intake carved into each door.','Twin-stacked angular tail lamps, a wing on tall posts and four exhausts together in the middle of the tail.'],
  stats:[['Accel',10.4,11],['Top',77,81],['Grip',13.4,14],['Brake',12.8,13]],
  body:{L:4.685,capF:.26,capR:.18,capTopK:.08,capBotK:.05,archGap:.03,archDrop:.03,denseX:[[3.18,3.4]],
    lines:{
      top:[[0,.42],[.15,.5],[.5,.58],[1,.67],[1.3,.73],[1.55,.79],[2.4,.87],[3.2,.96],[3.9,.99],[4.4,1.0],[4.6,.99],[4.685,.94]],
      crownY:[[0,.43],[.3,.6],[.7,.71],[1.03,.765],[1.5,.78],[2.2,.82],[2.9,.88],[3.4,.95],[3.85,.985],[4.4,1.0],[4.685,.95]],
      crownZ:[[0,.6],[.4,.74],[1.03,.84],[1.6,.8],[2.4,.76],[3,.8],[3.75,.87],[4.4,.86],[4.685,.8]],
      wY:[[0,.36],[.3,.52],[1.03,.67],[1.75,.56],[2.6,.55],[3.3,.62],[3.75,.7],[4.4,.72],[4.685,.66]],
      wZ:[[0,.85],[.25,.94],[.7,.985],[1.03,1.0],[1.5,.985],[2.2,.95],[2.8,.97],[3.3,1.0],[3.75,1.01],[4.3,.99],[4.685,.93]],
      sillY:[[0,.22],[.6,.2],[1.5,.2],[3.3,.2],[4.1,.25],[4.685,.35]],
      bot:[[0,.17],[.35,.11],[1.03,.1],[3.75,.1],[4.25,.18],[4.685,.32]],
      scoop:[[2.35,0],[2.6,.03],[2.95,.08],[3.2,.105],[3.3,.08],[3.38,0]],
      sillIn:.05,valley:.28,roll:.38,style:'facet',fillet:[.45,.25,.035,.05,.03,.1,.1,.1,.1,.025,.02,.3]}},
  wheels:{xF:1.03,xR:3.752,rF:.337,rR:.353,rimF:.254,rimR:.2667,twF:.275,twR:.345,zF:.855,zR:.835,steer:.2,
    rimStyle:{style:'spoke',n:5,w0:.026,w1:.036,twist:.3,conc:.05}},
  cabin:{pts:[[1.5,0],[1.82,.93],[2.08,1.08],[2.38,1.19],[2.68,1.23],[2.98,1.21],[3.3,1.14],[3.65,1.06],[4.05,0]],
    wsTop:2.36,rwTop:3.0,bx:null,cx:[3.02,2.78],inset:.015,tumble:.22,n:4.4,pillar:.06,
    mats:{roof:'trim',a:'trim',c:'paint',b:'trim'}},
  trimMat:'carbon',accentMat:'gloss',
  mats:{rim:{c:'#141518',m:.7,r:.2,cc:1},caliper:{c:'#f5c400',m:0,r:.3,cc:1}},
  mask:(p,n,api,e)=>{const [x,y]=p,LN=api.LN;
    const vent=X((-n[0]-.25)*.3,x-3.0,3.38-x,y-(LN.sillY(x)+.03),(LN.wY(x)-.025)-y);
    return [-1,U(X(LN.sillY(x)+.01-y,x-.3,4.3-x),X(.3-y,.45-x),X(.42-y,x-4.3)),U(vent,X((e-.045)*.5,x-2.8))];},
  seams:[seamX(1.55,.3,.72,-.3,.5),seamTop(.25,.55,.5),seamZ(.55,.25,1.35,.55)],
  extras(k){const L=k.L;
    const hT=[30,.14];
    k.F(pg([[.48,.46],[.86,.47],[.9,.52],[.58,.535]],[.008,.02,.012,.008]),'hl',0,true,hT);
    k.F(pg([[.52,.505],[.86,.49],[.88,.502],[.54,.517]],.003),'drl',1,true,hT);
    k.F(pg([[.82,.48],[.86,.47],[.875,.51],[.84,.515]],.003),'drl',1,true,hT);
    k.F(el(.66,.5,.016),'proj',1,true,hT);k.F(el(.74,.497,.016),'proj',1,true,hT);
    k.F(pg([[-.36,.2],[.36,.2],[.4,.34],[-.4,.34]],[.03,.03,.04,.04]),'grille',0,false);
    k.F(pg([[.48,.2],[.78,.22],[.76,.38],[.52,.36]],.02),'grille');
    k.F(rr(0,.17,1.3,.016,.006),'carbon',0,false);
    k.T(pg([[.4,.18],[.72,.2],[.72,.36],[.4,.34]],.03),'vent');
    {const x=4.36,y=k.topY(x),yw=1.12;
      for(const z of [-.5,.5])k.add(k.rbox('carbon',[x+.02,(y+yw)/2,z],[.04,(yw-y)/2,.01],.25));
      k.wing('carbon',x-.14,yw,.86,.28,.1,.06);}
    k.R(pg([[.42,.86],[.9,.84],[.91,.9],[.46,.9]],.008),'tl');
    k.R(pg([[.46,.876],[.89,.86],[.9,.872],[.47,.888]],.003),'tlGlow',1);
    k.R(pg([[.5,.78],[.86,.77],[.87,.81],[.52,.815]],.008),'tl');
    k.R(pg([[.54,.795],[.85,.787],[.86,.798],[.55,.806]],.003),'tlGlow',1);
    k.R(pg([[-.4,.56],[.4,.56],[.46,.72],[-.46,.72]],.02),'grille',0,false);
    k.R(rr(0,.42,.42,.09,.008),'plate',0,false);
    for(const z of [-.17,-.06,.06,.17])k.exhaust(z,.6,.042,.1);
    k.skirt(1.5,3.3);
    k.diffuser([-.7,-.42,-.14,.14,.42,.7],.8,.075,'carbon');
    k.mirrorPart(1.8,.8,'carbon','carbon',[.065,.04,.085]);
    k.wipers();
  }
});

/* ============ OLD FLAME — the last analogue hypercar ============ */
CARS.push({
  id:'oldflame',name:'Old Flame',short:'Old Flame',group:'Bosses',boss:true,tag:'Boss · $28,000',paint:'#c4161c',metallic:false,
  blurb:'Twin turbos, no assists, no mercy: the late-80s legend that every hypercar since has been measured against.',
  cues:'Ferrari F40 · Porsche 959 · Lamborghini Countach 5000 QV',
  notes:['At the real size: 4.36 m long on a 2.45 m wheelbase, 1.97 m wide and only 1.12 m tall, on 17-inch wheels.','A flat, low nose with the pop-up headlamps closed and the indicator lamps behind clear covers, and ducts let into the bonnet.','A louvred window over the engine, a full-width wing on the tail, four round tail lamps in black mesh and three exhausts.'],
  stats:[['Accel',10.8,11],['Top',82,81],['Grip',13.6,14],['Brake',12.6,13]],
  body:{L:4.358,capF:.22,capR:.14,capTopK:.08,capBotK:.05,archGap:.03,archDrop:.03,denseX:[[2.95,3.18]],
    lines:{
      top:[[0,.36],[.1,.42],[.5,.52],[1,.62],[1.35,.69],[1.5,.73],[2.3,.82],[3.0,.9],[3.6,.95],[4.2,.97],[4.33,.96],[4.358,.9]],
      crownY:[[0,.38],[.3,.53],[.7,.64],[1.0,.7],[1.5,.71],[2.2,.76],[2.8,.83],[3.3,.9],[3.7,.95],[4.3,.97],[4.358,.92]],
      crownZ:[[0,.62],[.4,.78],[1.0,.86],[1.6,.82],[2.4,.78],[3.0,.82],[3.45,.88],[4.2,.87],[4.358,.84]],
      wY:[[0,.3],[.3,.47],[1.0,.6],[1.7,.52],[2.6,.52],[3.45,.66],[4.2,.68],[4.358,.64]],
      wZ:[[0,.86],[.25,.95],[.7,.975],[1.0,.98],[1.6,.96],[2.3,.94],[2.9,.96],[3.45,.985],[4.2,.975],[4.358,.94]],
      sillY:[[0,.18],[.5,.17],[3.0,.17],[3.9,.24],[4.358,.32]],
      bot:[[0,.14],[.35,.1],[1.0,.09],[3.45,.09],[4.0,.16],[4.358,.28]],
      scoop:[[2.3,0],[2.5,.02],[2.8,.05],[3.0,.06],[3.1,.04],[3.16,0]],
      sillIn:.045,valley:.26,roll:.36,style:'facet',fillet:[.5,.25,.03,.05,.025,.1,.1,.1,.1,.025,.02,.3]}},
  wheels:{xF:1.0,xR:3.45,rF:.314,rR:.333,rimF:.2159,rimR:.2159,twF:.245,twR:.335,zF:.8,zR:.795,steer:.2,
    rimStyle:{style:'split',n:5,w0:.034,w1:.044,sepH:.028,sepR:.11,conc:.03}},
  cabin:{pts:[[1.45,0],[1.75,.86],[2.0,1.0],[2.3,1.1],[2.6,1.124],[2.9,1.1],[3.2,1.02],[3.55,.96],[4.0,0]],
    wsTop:2.28,rwTop:2.88,bx:null,cx:[2.95,2.7],inset:.015,tumble:.22,n:4.2,pillar:.06,
    mats:{roof:'paint',a:'paint',c:'paint',b:'trim'}},
  accentMat:'matte',
  mats:{rim:{c:'#b9bec4',m:1,r:.25,cc:.6},caliper:{c:'#c62828',m:0,r:.35,cc:1}},
  mask:(p,n,api,e)=>{const [x,y]=p,LN=api.LN;
    const vent=X((-n[0]-.25)*.3,x-2.85,3.16-x,y-(LN.sillY(x)+.03),(LN.wY(x)-.025)-y);
    return [-1,U(X(LN.sillY(x)+.005-y,x-.3,4.0-x),X(.26-y,.4-x),X(.4-y,x-4.0)),vent];},
  seams:[seamX(1.5,.28,.68,-.3,.5),seamTop(.3,.6,.45),seamZ(.6,.3,1.3,.45)],
  extras(k){const L=k.L;
    // the closed pop-up headlamps (their lids' outline), the lamps behind clear covers, the mouth, the bonnet ducts
    k.T(pg([[.55,.52],[.85,.52],[.85,.78],[.55,.78]],.01),'trim',0);
    k.F(pg([[.46,.37],[.84,.38],[.86,.44],[.5,.44]],[.01,.02,.02,.01]),'hl');
    k.F(rr(.58,.405,.1,.035,.008),'warm',1);k.F(rr(.74,.408,.1,.035,.008),'amber',1);
    k.F(pg([[-.5,.2],[.5,.2],[.56,.32],[-.56,.32]],[.03,.03,.03,.03]),'grille',0,false);
    k.F(pg([[.62,.2],[.86,.22],[.86,.32],[.64,.31]],.02),'grille');
    // (the front plate on the middle of the mouth, over its mesh, as the car carried it: the nose is upright only round the
    // mouth, and on the bonnet's slope above it a plate would be a blank pale slab the game can put no characters on)
    k.F(rr(0,.26,.46,.1,.008),'plate',1,false);
    for(const z of [.2,-.2])k.T(pg([[.35,z-.05],[.62,z-.035],[.62,z+.035],[.35,z+.05]],.01),'void',0,false);
    // the louvred window over the engine, the wing across the tail
    for(let i=0;i<10;i++){const x=3.12+i*.08,y=k.topY(x),s=(k.topY(x+.01)-k.topY(x-.01))/.02;
      k.add(k.rbox('matte',[x,y+.012,0],[.03,.005,.5],.25,M3.rz(Math.atan(s))));}
    {const yw=1.06;k.wing('paint',4.0,yw,.92,.34,.1,.02);
      for(const z of [-.93,.93])k.add(k.rbox('paint',[4.17,(yw+.9)/2,z],[.2,(yw-.88)/2+.03,.012],.2));}
    // four round tail lamps in black mesh, three exhausts
    k.R(rr(0,.7,1.74,.3,.03),'grille',0,false);
    for(const u of [.5,.74]){k.R(el(u,.76,.068),'tl',1);k.R(el(u,.76,.052),'tlGlow',2);}
    k.R(rr(0,.5,.46,.1,.008),'plate',0,false);
    for(const z of [-.1,0,.1])k.exhaust(z,.38,.042,.1);   // (their bezels clear of the plate)
    k.diffuser([-.6,-.3,0,.3,.6],.6,.05,'trim');
    k.mirrorPart(1.72,.74,'paint','paint',[.07,.04,.08]);
    k.wipers(1);
  }
});

/* ============ APEX — the 16-cylinder hypercar ============ */
CARS.push({
  id:'apex',name:'Apex',short:'Apex',group:'Bosses',boss:true,tag:'Boss · $50,000',paint:'#1a3a8c',metallic:true,
  blurb:'Sixteen cylinders, four turbos, and 400 km/h. The last boss of the last highway.',
  cues:'Bugatti Chiron · Bugatti Veyron · Koenigsegg Regera',
  notes:['At the real size: 4.54 m long on a 2.71 m wheelbase, 2.04 m wide and 1.21 m tall, on 20 and 21-inch wheels.','A horseshoe grille in a chrome frame, four headlamps in each slim housing, and the great curved line round the cabin.','A single blade of light across the whole tail, a vast diffuser and a wide exhaust in the middle.'],
  stats:[['Accel',11.5,11],['Top',84,81],['Grip',14,14],['Brake',13.4,13]],
  body:{L:4.544,capF:.32,capR:.22,capTopK:.1,capBotK:.06,archGap:.025,archDrop:.02,denseX:[[3.1,3.32]],
    lines:{
      top:[[0,.44],[.15,.52],[.5,.6],[.98,.68],[1.3,.74],[1.5,.78],[2.4,.86],[3.2,.93],[3.9,.95],[4.35,.97],[4.5,.96],[4.544,.91]],
      crownY:[[0,.46],[.35,.64],[.7,.74],[.98,.78],[1.5,.775],[2.2,.79],[2.9,.84],[3.4,.9],[3.8,.94],[4.35,.965],[4.544,.93]],
      crownZ:[[0,.62],[.4,.76],[.98,.84],[1.6,.8],[2.4,.75],[3,.79],[3.69,.86],[4.35,.85],[4.544,.78]],
      wY:[[0,.36],[.3,.53],[.98,.7],[1.7,.56],[2.6,.55],[3.3,.62],[3.69,.7],[4.35,.7],[4.544,.66]],
      wZ:[[0,.84],[.25,.94],[.7,.99],[.98,1.005],[1.6,.97],[2.3,.945],[2.9,.97],[3.4,1.005],[3.69,1.015],[4.25,.995],[4.544,.93]],
      sillY:[[0,.22],[.6,.2],[3.4,.2],[4.0,.25],[4.544,.34]],
      bot:[[0,.16],[.35,.105],[.98,.1],[3.7,.1],[4.15,.17],[4.544,.29]],
      scoop:[[2.55,0],[2.72,.03],[2.92,.06],[3.08,.065],[3.18,.03],[3.24,0]],scoopMid:.5,scoopW:.4,
      sillIn:.055,valley:.3,roll:.42,style:'smooth'}},
  wheels:{xF:.98,xR:3.691,rF:.34,rR:.356,rimF:.254,rimR:.2667,twF:.285,twR:.345,zF:.86,zR:.835,steer:.2,
    rimStyle:{style:'spoke',n:7,w0:.02,w1:.028,twist:.4,conc:.05}},
  cabin:{pts:[[1.5,0],[1.85,.95],[2.1,1.08],[2.4,1.18],[2.7,1.212],[3.0,1.19],[3.3,1.12],[3.65,1.04],[4.0,0]],
    wsTop:2.36,rwTop:2.95,bx:null,cx:[3.0,2.8],inset:.015,tumble:.22,n:3.8,pillar:.06,
    mats:{roof:'paint',a:'trim',c:'trim',b:'trim'}},
  cabinTrimMat:'gloss',accentMat:'gloss',cabinAccentMat:'chrome',
  mats:{rim:{c:'#c9ccd1',m:1,r:.18,cc:.8},caliper:{c:'#1a3a8c',m:0,r:.3,cc:1}},
  mask:(p,n,api,e)=>{const [x,y]=p,LN=api.LN;
    return [-1,U(X(LN.sillY(x)-y,x-.3,4.2-x),X(.3-y,.45-x),X(.44-y,x-4.1)),(e-.014)*.6];},
  seams:[seamX(1.55,.3,.76,-.3,.5)],
  extras(k){const L=k.L;
    const hT=[28,.14];
    // the horseshoe grille in its chrome frame, the two big intakes either side, four lamps in each housing
    // (kept on the nose's face, its top just where the bonnet starts to fall back: higher up, the bonnet is so shallow that the
    // horseshoe and its frame stretch far back along it, and their tops miss the body)
    const hs=[[-.17,.24],[.17,.24],[.2,.36],[.18,.5],[.11,.575],[0,.59],[-.11,.575],[-.18,.5],[-.2,.36]].map(([u,v])=>[u,.24+(v-.24)*.66]);
    k.F(pg(hs.map(([u,v])=>[u*1.12,.24+(v-.24)*1.06]),.02),'chrome',0,false);
    k.F(pg(hs,.02),'grille',1,false);
    k.F(pg([[.3,.2],[.8,.22],[.82,.42],[.36,.42]],[.03,.04,.04,.03]),'grille');
    k.F(rr(0,.17,1.2,.014,.006),'gloss',0,false);
    k.F(pg([[.36,.46],[.82,.49],[.86,.54],[.42,.52]],[.01,.03,.02,.01]),'hl',0,true,hT);
    for(const u of [.48,.58,.68,.77])k.F(rr(u,.502+(u-.48)*.06,.05,.016,.005),'proj',1,true,hT);
    k.F(pg([[.42,.485],[.82,.508],[.83,.516],[.43,.493]],.003),'drl',1,true,hT);
    // the C line round the door, in a dark band edged in chrome: up to just under the belt line (above it a side decal would
    // miss the body and land on whatever is deeper in)
    {const c=[3.0,.66],top=Math.min(k.api.cab.baseY(2.65),k.api.cab.baseY(2.85))-.012;
      // (laid as short quads: a decal is fanned out from its middle, which a curved band does not contain)
      const band=(r0,r1,mat,layer)=>{const at=(r,i)=>{const s0=Math.asin(clamp((top-c[1])/r,-1,1)),a=Math.PI-s0+(Math.PI*1.38-(Math.PI-s0))*i/24;return [c[0]+r*Math.cos(a)*.75,c[1]+r*Math.sin(a)];};
        for(let i=0;i<24;i++)k.S([at(r0,i),at(r0,i+1),at(r1,i+1),at(r1,i)],mat,layer);};
      band(.43,.38,'trim',0);band(.43,.418,'chrome',1);}
    // the roof spine
    {const x0=2.2,x1=3.6,n=14;for(let i=0;i<n;i++){const x=lerp(x0,x1,(i+.5)/n),s=(k.roofY(x+.01)-k.roofY(x-.01))/.02;k.add(k.rbox('paint',[x,k.roofY(x)+.006,0],[(x1-x0)/n/2+.03,.012,.012],.15,M3.rz(Math.atan(s))));}}
    // a single blade of light across the tail, the mesh panel, the diffuser and the wide exhaust
    k.R(rr(0,.84,1.8,.05,.012),'tl',0,false);
    k.R(rr(0,.84,1.76,.018,.006),'tlGlow',1,false);
    k.R(pg([[-.7,.44],[.7,.44],[.78,.74],[-.78,.74]],.03),'grille',1,false);
    k.R(rr(0,.4,.5,.09,.008),'plate',0,false);
    k.add(k.rbox('chrome',[L-.04,.58,0],[.04,.05,.2],.4));k.add(k.rbox('void',[L-.005,.58,0],[.008,.035,.18],.3));
    k.skirt(1.45,3.25);
    k.diffuser([-.75,-.5,-.25,0,.25,.5,.75],.85,.08,'carbon');
    {const x=4.3,y=k.topY(x);k.add(extrude('gloss',[[0,0],[.18,0],[.2,.03],[.03,.012]],-.84,.84,false).xf(M3.I(),[x,y-.006,0]));}
    k.mirrorPart(1.8,.82,'paint','trim',[.06,.03,.07]);
    k.wipers();
  }
});

Object.assign(INTERIORS,{
  overdrive:{hx:2.9,floor:.2,cush:.4,dd:.56,tilt:22,wheel:{style:'sport',r:.185,t:.018},seat:'sport',seatMat:'iOdS',insertMat:'iOdI',
    cluster:'dials5',bezel:false,shifter:'ball',trimMat:'iSoft',rear:{hx:3.6,cush:.4,back:.24},shell:'#232427',shelf:'#111214',tint:.48,
    mats:{iOdS:{c:'#26272a',r:.85},iOdI:{c:'#3a3c40',r:.95,pat:10},iGauge:{c:'#f2f2ee',e:[1.2,1.2,1.2],pat:7}},
    note:'Interior: a cockpit-style dash wrapped round the driver, white-faced dials, cloth sport seats and a stubby 6-speed.'},
  risingsun:{hx:2.95,floor:.25,cush:.47,dd:.6,wheel:{style:'sport',r:.185,t:.02},markMat:'iRsR',paddles:true,seat:'bucket',seatMat:'iRsS',insertMat:'iRsI',
    cluster:'dials2',bezel:true,screen:'land',shifter:'auto',trimMat:'iCarbon',rear:{hx:3.7,cush:.46,back:.27},shell:'#1b1c1f',shelf:'#0e0f11',tint:.5,
    mats:{iRsS:{c:'#1c1c1e',r:.6,cc:.15},iRsI:{c:'#2a2b2e',r:.9,pat:11},iRsR:{c:'#c8102e',r:.4,cc:.4},iGauge:{c:'#0a0a0a',e:[2.4,.7,.3],pat:7}},
    note:'Interior: black leather bucket seats, a carbon dash, red-lit dials in chrome rings, a landscape screen and paddles behind the wheel.'},
  blackice:{hx:2.98,floor:.23,cush:.48,dd:.6,wheel:{style:'flat',r:.185,t:.02},markMat:'iBiR',paddles:true,seat:'sport',seatMat:'iBiS',insertMat:'iBiQ',
    cluster:'screen',screen:'wide',shifter:'auto',trimMat:'iCarbon',rear:{hx:3.88,cush:.5,back:.31},shell:'#1b1c1f',shelf:'#0e0f11',tint:.5,
    mats:{iBiS:{c:'#1a1a1c',r:.65,cc:.1},iBiQ:{c:'#2a1416',r:.85,pat:9},iBiR:{c:'#c8102e',r:.4,cc:.4},iScreen:{c:'#05070a',e:[.8,1.3,2.4],pat:8}},
    note:'Interior: black leather sport seats with honeycomb-quilted red centres, carbon trim, a wide twin screen and a flat-bottomed wheel with paddles.'},
  kingpin:{hx:3.18,floor:.38,cush:.68,dd:.62,tilt:24,wheel:{style:'flat',r:.19,t:.021},markMat:'iKpY',paddles:true,seat:'bucket',seatMat:'iKpS',insertMat:'iKpQ',
    cluster:'screen',screen:'tablet',shifter:'buttons',trimMat:'iCarbon',rear:{hx:4.02,cush:.7,style:'buckets'},shell:'#1b1c1f',shelf:'#0e0f11',tint:.5,
    mats:{iKpS:{c:'#141416',r:.6,cc:.15},iKpQ:{c:'#3a2c0c',r:.85,pat:9},iKpY:{c:'#e8b10f',r:.4,cc:.4},iScreen:{c:'#05070a',e:[2.2,1.6,.4],pat:8}},
    note:'Interior: four black leather buckets with quilted gold-stitched centres, carbon trim, stacked touchscreens and a flat-bottomed wheel with paddles.'},
  widowmaker:{hx:2.7,floor:.17,cush:.33,dd:.55,wheel:{style:'race',r:.18,t:.02},markMat:'iWmY',seat:'race',seatMat:'iCarbon',insertMat:'iWmQ',harness:'iWmB',
    cluster:'dials5',bezel:false,shifter:'pistol',tunnel:true,trimMat:'iCarbon',shell:'#18181a',shelf:'#0a0a0b',tint:.45,
    mats:{iWmQ:{c:'#232325',r:.95,pat:9},iWmY:{c:'#f5c400',r:.4,cc:.4},iWmB:{c:'#c8102e',r:.8},iGauge:{c:'#0a0a0a',e:[2.4,2.0,1.4],pat:7}},
    extras:bulkhead('iCarbon'),
    note:'Interior: carbon race buckets with red six-point harnesses, five round dials, a suede race wheel with a yellow 12 o\u2019clock mark and a short-shift gear lever.'},
  knightfall:{hx:3.1,floor:.2,cush:.38,dd:.58,wheel:{style:'flat',r:.185,t:.019},markMat:'iKfT',paddles:true,seat:'bucket',seatMat:'iKfS',insertMat:'iKfQ',
    cluster:'screen',screen:'land',shifter:'buttons',trimMat:'iCarbon',rear:{hx:3.72,cush:.36,back:.22},shell:'#2a1d14',shelf:'#120d0a',tint:.45,
    mats:{iKfS:{c:'#5a3a22',r:.55,cc:.2},iKfQ:{c:'#4a2e1a',r:.6,pat:11},iKfT:{c:'#c9a227',r:.4,cc:.4},iScreen:{c:'#05070a',e:[1.6,1.4,1.1],pat:8}},
    note:'Interior: hand-stitched tan leather with pleated seats, carbon trim, a digital cluster, gear buttons across the dash and two little rear seats.'},
  silverarrow:{hx:3.2,floor:.18,cush:.34,dd:.56,wheel:{style:'race',r:.18,t:.02},markMat:'iSaY',paddles:true,seat:'race',seatMat:'iCarbon',insertMat:'iSaQ',harness:'iSaB',
    cluster:'screen',screen:'land',shifter:'buttons',trimMat:'iCarbon',consoleMat:'iCarbon',shell:'#141416',shelf:'#0a0a0b',tint:.5,
    mats:{iSaQ:{c:'#2a2b2e',r:.95,pat:9},iSaY:{c:'#f5c400',r:.4,cc:.4},iSaB:{c:'#f5c400',r:.8},iScreen:{c:'#05070a',e:[2.0,1.8,1.2],pat:8}},
    extras:bulkhead('iCarbon'),
    note:'Interior: carbon race buckets with yellow harnesses, suede and carbon everywhere, a digital cluster, a wide console and a yellow-marked race wheel.'},
  sidewinder:{hx:2.72,floor:.16,cush:.31,dd:.55,wheel:{style:'flat',r:.17,t:.02},markMat:'iSwR',paddles:true,seat:'race',seatMat:'iSwS',insertMat:'iSwQ',
    cluster:'screen',screen:'land',shifter:'buttons',floating:true,tunnel:false,consoleMat:'iCarbon',trimMat:'iCarbon',shell:'#18181a',shelf:'#0a0a0b',tint:.45,
    mats:{iSwS:{c:'#1a1a1c',r:.6,cc:.15},iSwQ:{c:'#5a0d10',r:.85,pat:9},iSwR:{c:'#d4351c',r:.4,cc:.4},iScreen:{c:'#05070a',e:[2.2,.6,.3],pat:8}},
    extras:bulkhead('iCarbon'),
    note:'Interior: race buckets in black with red quilted centres, a squared-off wheel with paddles, a driver-angled screen and the long ridge of buttons down the console.'},
  oldflame:{hx:2.64,floor:.15,cush:.29,dd:.52,wheel:{style:'sport',r:.18,t:.02},seat:'race',seatMat:'iOfR',insertMat:'iOfR',
    cluster:'dials5',bezel:false,shifter:'ball',knobMat:'iChrome',tunnel:true,consoleMat:'iOfC',dashMat:'iOfD',trimMat:'iOfC',doorMat:'iOfC',shell:'#1a1a1b',shelf:'#0a0a0b',tint:.45,
    mats:{iOfR:{c:'#a1121a',r:.9,pat:10},iOfC:{c:'#1c1f23',r:.4,cc:.6,pat:3},iOfD:{c:'#262628',r:.95},iGauge:{c:'#0a0a0a',e:[2.4,1.9,1.2],pat:7}},
    extras:bulkhead('iOfC'),
    note:'Interior: bare carbon weave everywhere, red cloth race seats, felt on the dash, five round dials, a three-spoke wheel and an open-gated gear lever.'},
  apex:{hx:2.74,floor:.16,cush:.31,dd:.55,wheel:{style:'flat',r:.18,t:.02},markMat:'iApB',seat:'bucket',seatMat:'iApS',insertMat:'iApQ',
    cluster:'dials2',bezel:true,shifter:'buttons',floating:true,tunnel:false,consoleMat:'iChrome',trimMat:'iChrome',doorMat:'iApD',glow:true,shell:'#1d2a4a',shelf:'#0e1220',tint:.45,
    mats:{iApS:{c:'#1d2a4a',r:.55,cc:.2},iApQ:{c:'#16213a',r:.6,pat:9},iApD:{c:'#24314f',r:.6},iApB:{c:'#c9ccd1',r:.3,cc:.4},iGauge:{c:'#0a0a0a',e:[1.6,1.9,2.6],pat:7}},
    extras:bulkhead('iApD'),
    note:'Interior: blue quilted leather buckets, a polished aluminium spine down the middle of the cabin, round dials in chrome rings and soft blue light lines.'},
});
