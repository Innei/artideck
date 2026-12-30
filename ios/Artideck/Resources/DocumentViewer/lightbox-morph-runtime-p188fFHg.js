import{At as e,Ct as t,Dt as n,Et as r,Ft as i,It as a,Lt as o,Mt as s,Nt as c,Ot as l,Pt as u,Rt as d,Tt as f,Xn as p,bt as m,jt as h,ur as g,wt as _,xt as v,yt as y,zt as b}from"./app-host.js";var x=g(p(),1),S=1e3,C=50,w=0,T=0,E=!1,D=!1,O,k=!1,A=-1/0,j,M=!1,N=``;function P(){w===0&&!D&&O===void 0&&te()}function F(){D=!0}function I(e){e.cancelable&&e.preventDefault()}function L(e){e.touches.length>0||(D=!1,P())}function R(e){k!==e&&(k=e,document.removeEventListener(`wheel`,z,{capture:!0}),document.addEventListener(`wheel`,z,{capture:!0,passive:e}))}function z(e){clearTimeout(O),O=setTimeout(B,S);let t=e.timeStamp-A;A=e.timeStamp,j!==void 0&&(e.timeStamp-j<C&&(M=!0),j=void 0),k||(w===0&&e.target!==document.documentElement&&(!M||t>=C)?R(!0):(e.cancelable&&e.preventDefault(),e.stopPropagation()))}function B(){O=void 0,P()}function ee(){if(E)return;E=!0,D=!1;let e=document.documentElement;N=e.style.overscrollBehaviorX,e.style.overscrollBehaviorX=`none`,document.addEventListener(`touchstart`,F,{capture:!0,passive:!0}),document.addEventListener(`touchmove`,I,{capture:!0,passive:!1}),document.addEventListener(`touchend`,L,{capture:!0,passive:!0}),document.addEventListener(`touchcancel`,L,{capture:!0,passive:!0}),document.addEventListener(`wheel`,z,{capture:!0,passive:!1})}function te(){E&&(E=!1,k=!1,j=void 0,M=!1,clearTimeout(O),O=void 0,document.documentElement.style.overscrollBehaviorX=N,document.removeEventListener(`touchstart`,F,{capture:!0}),document.removeEventListener(`touchmove`,I,{capture:!0}),document.removeEventListener(`touchend`,L,{capture:!0}),document.removeEventListener(`touchcancel`,L,{capture:!0}),document.removeEventListener(`wheel`,z,{capture:!0}))}function ne(e){if(typeof document>`u`)return()=>{};w+=1,ee(),e===`close`&&(j=performance.now()),R(!1);let t=T,n=!1;return()=>{n||t!==T||(n=!0,--w,P())}}var V=e=>Number(e.toFixed(4)),H=(e,t,n)=>e+(t-e)*n;function re(e){let[t=0,n=t,r=t,i=n]=e.trim().split(/\s+/).map(e=>Number.parseFloat(e)).filter(e=>Number.isFinite(e)&&e>=0);return[t,n,r,i]}function ie(e,t){return t>0?e/t:0}function ae(e,t,n,r){let{w0:i,h0:a,w:o,h:s,w1:c,h1:l}=r,u=Math.min(i,a),d=Math.min(c,l),f=Math.min(o,s),p=o>0?o:1,m=s>0?s:1,h=e.map((e,r)=>H(ie(e,u),ie(t[r],d),n)*f),g=h.map(e=>V(e*c/p)),_=h.map(e=>V(e*l/m));return`${g.map(e=>`${e}px`).join(` `)} / ${_.map(e=>`${e}px`).join(` `)}`}var U=`data-ramka-vt-composited`,W=`data-ramka-vt-composited-css`,G={group:`ramka-vt-cm-group`,radius:`ramka-vt-cm-radius`,old:`ramka-vt-cm-old`,new:`ramka-vt-cm-new`},oe=16;function K(e,t){return`${e}-${t}`}var q=null,se=0,J=null,ce=null;function le(){if(se=0,q)for(;q.cssRules.length>0;)q.deleteRule(q.cssRules.length-1)}function ue(){typeof document<`u`&&r()&&(J!=null&&(clearTimeout(J),J=null),q?se>=oe&&le():(q=new CSSStyleSheet,document.adoptedStyleSheets=[...document.adoptedStyleSheets,q],se=0))}function de(){return se>=oe&&le(),se++}function fe(){q&&q.cssRules.length!==0&&(J!=null&&clearTimeout(J),J=setTimeout(()=>{J=null,document.documentElement.hasAttribute(W)||document.documentElement.hasAttribute(n.viewTransition)||le()},1500))}function pe(e){if(r()){q||ue();for(let t of e)q.insertRule(t,q.cssRules.length)}else ce?.release(),ce=f(e.join(`
`),`data-ramka-vt-composited-css`)}var me=`inset: 0 auto auto 0 !important;`,Y=`::view-transition-group(${e})`,he=`::view-transition-old(${e})`,ge=`::view-transition-new(${e})`;function _e(){return typeof window<`u`&&window.__RAMKA_VT_COMPOSITED__!==!1}function ve(){return typeof window<`u`&&`GestureEvent`in window}function ye(e,t,n,r){let i=n===`borderRadius`?`border-radius`:`transform`;return`@keyframes ${e} {
${t.map((e,a)=>{let o=r&&(a===0||a===t.length-1)?` ${r}`:``;return`${(e.offset*100).toFixed(3)}% { ${i}: ${String(e[n])};${o} }`}).join(`
`)}
}`}function be(){_(`data-ramka-vt-composited-style`,()=>`
:root[${U}]${Y} {
  animation: none !important;
  transform-origin: 0 0 !important;
}
:root[${U}]:not([${n.crossfade}])${he},
:root[${U}]:not([${n.crossfade}])${ge} {
  width: auto !important;
  height: auto !important;
  ${me}
  transform-origin: 0 0 !important;
  animation: none !important;
}
`)}function xe(){let e=`
  animation-duration: var(${t.vtDuration}, ${y.default.duration}ms) !important;
  animation-timing-function: linear !important;
  animation-delay: 0s !important;
  animation-fill-mode: both !important;`,r=e=>{let t=`:root[${W}="${e}"]`,r=`${t}:not([${n.crossfade}])`;return`
${t}${Y} {
  animation-name: ${K(G.group,e)}, ${K(G.radius,e)} !important;
}
${r}${he} {
  animation-name: ${K(G.old,e)} !important;
}
${r}${ge} {
  animation-name: ${K(G.new,e)} !important;
}`};_(`data-ramka-vt-composited-css-static`,()=>`
:root[${W}]${Y} {
  transform-origin: 0 0 !important;${e}
}
:root[${W}]:not([${n.crossfade}])${he},
:root[${W}]:not([${n.crossfade}])${ge} {
  ${me}
  transform-origin: 0 0 !important;${e}
}
${Array.from({length:oe},(e,t)=>r(t)).join(`
`)}
`)}var X=.001;function Se(e){if(typeof e!=`string`)return null;let t=e.trim(),n=/^matrix\(([^)]+)\)$/.exec(t);if(n){let e=n[1].split(`,`).map(e=>Number.parseFloat(e));if(e.length!==6||e.some(e=>!Number.isFinite(e)))return null;let[t,r,i,a,o,s]=e;return Math.abs(r)>X||Math.abs(i)>X||t<=0||a<=0?null:{sx:t,sy:a,tx:o,ty:s}}if(n=/^matrix3d\(([^)]+)\)$/.exec(t),n){let e=n[1].split(`,`).map(e=>Number.parseFloat(e));return e.length!==16||e.some(e=>!Number.isFinite(e))||[e[1],e[2],e[3],e[4],e[6],e[7],e[8],e[9],e[11],e[14]].some(e=>Math.abs(e)>X)||Math.abs(e[10]-1)>X||Math.abs(e[15]-1)>X||e[0]<=0||e[5]<=0?null:{sx:e[0],sy:e[5],tx:e[12],ty:e[13]}}return null}function Z(e){if(typeof e!=`string`)return null;let t=Number.parseFloat(e);return Number.isFinite(t)&&t>0?t:null}var Ce=1.5;function we(e,t,n,r){if(!r.isConnected||Math.abs(e.sx-1)>X||Math.abs(e.sy-1)>X)return null;let i;try{i=r.getBoundingClientRect()}catch{return null}return!(i.width>0&&i.height>0)||Math.abs(i.width-t)>Ce||Math.abs(i.height-n)>Ce||Math.abs(i.left-e.tx)<=Ce&&Math.abs(i.top-e.ty)<=Ce?null:{sx:1,sy:1,tx:i.left,ty:i.top}}var Q=e=>Number(e.toFixed(4));function Te(e,t,n){_e()&&e.ready&&e.ready.then(()=>Ee(e,t,n??null)).catch(()=>{})}function Ee(e,t,r){let i=document.documentElement,a=i.hasAttribute(n.crossfade);if(typeof document.getAnimations!=`function`)return;let s=document.getAnimations().filter(e=>e.effect?.pseudoElement===Y).find(e=>(e.animationName??``).startsWith(`-ua-view-transition-group-anim`));if(!s||!s.effect)return;let c=s.effect,l=[];try{l=c.getKeyframes()}catch{l=[]}let u=l.find(e=>(e.computedOffset??e.offset??0)===0);if(!u)return;let d=Se(u.transform),f=Z(u.width),p=Z(u.height);if(!d||f==null||p==null)return;let m=c.getComputedTiming(),h=typeof m.duration==`number`?m.duration:NaN;if(!Number.isFinite(h)||h<=0)return;let{duration:g,ease:_}=v(),y=s.currentTime,b=typeof y==`number`&&Number.isFinite(y)?Math.max(0,Math.min(y,h)):0,x=l.find(e=>(e.computedOffset??e.offset)===1),S=x?Se(x.transform):null,C=x?Z(x.width):null,w=x?Z(x.height):null;if(!S||C==null||w==null){s.pause(),s.currentTime=h;let e=getComputedStyle(i,Y);if(S=Se(e.transform),C=Z(e.width),w=Z(e.height),!S||C==null||w==null){s.currentTime=0,s.play();return}}if(r&&ve()){let e=i.getAttribute(n.viewTransition);e===`opening`?d=we(d,f,p,r)??d:e===`closing`&&(S=we(S,C,w,r)??S)}let T=getComputedStyle(i,Y),E=T.transformOrigin.split(` `).map(e=>Number.parseFloat(e)),D=Number.parseFloat(T.width),O=Number.parseFloat(T.height),k=Number.isFinite(E[0])&&Number.isFinite(D)&&D>0?E[0]/D:.5,A=Number.isFinite(E[1])&&Number.isFinite(O)&&O>0?E[1]/O:.5;s.cancel();let j=ve();j||(be(),i.setAttribute(U,``));let M=re(t?.from??``),N=re(t?.to??``),P=[...M,...N].some(e=>e>0),F=Math.min(120,Math.max(24,Math.round(g/8))),I=[],L=[],R=[],z=[],B=(e,t,n)=>e+(t-e)*n,ee=d,te=S,ne=e=>{let t=B(f,C,e),n=B(p,w,e),r=B(ee.sx,te.sx,e),i=B(ee.sy,te.sy,e),a=B(ee.tx,te.tx,e),o=B(ee.ty,te.ty,e),s=t*r,c=n*i,l=a+k*t*(1-r),u=o+A*n*(1-i),d=null;P&&(d=ae(M,N,e,{w0:f,h0:p,w:t,h:n,w1:C,h1:w}));let m=(e,r)=>{let i=Math.max(t/e,n/r),a=(t-i*e)/2*C/t,o=(n-i*r)/2*w/n;return`translate(${Q(a)}px, ${Q(o)}px) scale(${Q(i*C/t)}, ${Q(i*w/n)})`};return{group:`translate(${Q(l)}px, ${Q(u)}px) scale(${Q(s/C)}, ${Q(c/w)})`,radius:d,old:m(f,p),new:m(C,w)}};for(let e=0;e<=F;e++){let t=e/F,n=ne(_(t));I.push({offset:t,transform:n.group}),P&&L.push({offset:t,borderRadius:n.radius}),a||(R.push({offset:t,transform:n.old}),z.push({offset:t,transform:n.new}))}let V=e=>({duration:g,easing:`linear`,fill:`both`,pseudoElement:e}),H=[];if(j){xe();let e=de(),t=[ye(K(G.group,e),I,`transform`),ye(K(G.radius,e),P?L:[],`borderRadius`)];a||t.push(ye(K(G.old,e),R,`transform`,`width: ${Q(f)}px; height: ${Q(p)}px;`),ye(K(G.new,e),z,`transform`,`width: ${Q(C)}px; height: ${Q(w)}px;`)),pe(t),i.setAttribute(W,String(e))}else{try{H.push(i.animate(I,V(Y))),P&&H.push(i.animate(L,V(Y))),a||(H.push(i.animate(R,V(he))),H.push(i.animate(z,V(ge))))}catch{for(let e of H)e.cancel();i.removeAttribute(U),s.currentTime=0,s.play();return}let e=document.timeline?.currentTime,t=o()&&typeof e==`number`;for(let n of H)t?n.startTime=e-b:b>0&&(n.currentTime=b)}e.finished.finally(()=>{for(let e of H)e.cancel();i.removeAttribute(U),i.removeAttribute(W),fe()})}function De(e){let t=e.trim();return t!==``&&t.toLowerCase()!==`none`}function Oe(e){let t=e.style;if(t&&De(t.getPropertyValue(`view-transition-name`)))return!0;let n=e.styleSheet;if(n&&ke(n))return!0;let r=e.cssRules;if(r){for(let e of Array.from(r))if(Oe(e))return!0}return!1}function ke(e){let t;try{t=e.cssRules}catch{return!1}for(let e of Array.from(t))if(Oe(e))return!0;return!1}function Ae(e){for(let t of e)if(ke(t))return!0;return!1}var je=null;function Me(e){return`${e.styleSheets.length}/${e.adoptedStyleSheets?.length??0}`}function Ne(e=document){if(e.querySelector(`[style*="view-transition-name"]`))return!0;let t=Me(e);if(je&&je.key===t)return je.result;let n=Ae(Array.from(e.styleSheets))||Ae(e.adoptedStyleSheets??[]);return je={key:t,result:n},n}function Pe(e){return document.startViewTransition(e)}var Fe=8,Ie=1e3;function Le(){let e=typeof window<`u`?window.visualViewport:null;return{innerW:window.innerWidth,innerH:window.innerHeight,vvH:e?.height??null,scrollX:Math.round(window.scrollX),scrollY:Math.round(window.scrollY)}}function Re(e){return`${e.innerW}x${e.innerH}|vv:${e.vvH??`n`}|s:${e.scrollX},${e.scrollY}`}function ze(e){return e.vvH==null||Math.abs(e.innerH-e.vvH)<=1}function Be(){return typeof navigator<`u`&&/jsdom/i.test(navigator.userAgent)?Promise.resolve():new Promise(e=>{let t=performance.now(),n=Re(Le()),r=0,i=()=>{let a=Le(),o=Re(a),s=ze(a),c=performance.now()-t;o===n&&s?r+=1:(n=o,r=0),r>=Fe||c>=Ie&&s||c>=Ie*1.5?e():requestAnimationFrame(i)};requestAnimationFrame(i)})}function Ve(){return typeof navigator<`u`&&/jsdom/i.test(navigator.userAgent)?!1:a()}function He(e,t=200){if(!e)return Promise.resolve();let n=e.tagName===`IMG`?e:e.querySelector(`img`);return!n||!(`decode`in n)||n.complete&&n.naturalWidth>0?Promise.resolve():new Promise(e=>{let r=!1,i=()=>{r||(r=!0,e())};n.decode().then(i,i),setTimeout(i,t)})}function Ue(e){if(!e)return null;let t=e.tagName===`IMG`?e:e.querySelector(`img`);return!t||!(`decode`in t)||t.complete&&t.naturalWidth>0?null:t}function We(e){if(!e)return!1;let t=e.getBoundingClientRect();return t.width>0&&t.height>0}function Ge(e,t){return e===`both`?!0:t===`opening`?e===`open`:e===`close`}function Ke(e){let t=[],n=``,r=0;for(let i of e)i===`(`?r+=1:i===`)`&&(r=Math.max(0,r-1)),/\s/.test(i)&&r===0?(n&&t.push(n),n=``):n+=i;return n&&t.push(n),t}var qe=1e9;function Je(e,t,n){let r=e.trim().toLowerCase();if(!r)return 0;if(/infinity/i.test(r))return qe;if(r.endsWith(`%`)){let e=Number.parseFloat(r);return Number.isFinite(e)?Math.max(0,n*e/100):qe}let i=Number.parseFloat(r);if(!Number.isFinite(i))return qe;if(r.endsWith(`rem`)){let e=Number.parseFloat(getComputedStyle(document.documentElement).fontSize)||16;return Math.max(0,i*e)}if(r.endsWith(`em`)){let e=Number.parseFloat(getComputedStyle(t).fontSize)||16;return Math.max(0,i*e)}return Math.max(0,i)}function Ye(e){return Math.round(e*100)/100}function Xe(e){let t=getComputedStyle(e).borderRadius.trim();if(!t)return`0px`;let{width:n,height:r}=e.getBoundingClientRect();if(!(n>0&&r>0))return`0px`;let i=Ke(t.split(`/`)[0].trim());if(i.length===0)return`0px`;let[a,o=a,s=a,c=o]=i,[l,u,d,f]=[a,o,s,c].map(t=>Je(t,e,n)),p=Math.min(1,n/(l+u),n/(f+d),r/(u+d),r/(l+f)),[m,h,g,_]=[l,u,d,f].map(e=>Ye(e*p)),v;return v=_===h?g===m?h===m?[m]:[m,h]:[m,h,g]:[m,h,g,_],v.map(e=>`${e}px`).join(` `)}function Ze(e,t){e.setAttribute(n.viewTransitionPreset,m(t)?t:`default`)}var Qe=.5,$e=1;function et(e){let t=e.offsetWidth,n=e.offsetHeight;if(!(t>0&&n>0))return{horizontal:!1,vertical:!1};let r=document.documentElement.clientWidth,i=document.documentElement.clientHeight;return{horizontal:t>=r-Qe,vertical:n>=i-Qe}}var tt=new WeakMap;function nt(e){if(!o())return null;let t=et(e);if(!t.horizontal&&!t.vertical)return null;let n=e.closest(`[${l.slide}]`)??e;tt.get(n)?.();let r=n.style.paddingLeft,i=n.style.paddingRight,a=n.style.paddingTop,s=n.style.paddingBottom,c=getComputedStyle(n),u=$e;t.horizontal&&(n.style.paddingLeft=`${(parseFloat(c.paddingLeft)||0)+u}px`,n.style.paddingRight=`${(parseFloat(c.paddingRight)||0)+u}px`),t.vertical&&(n.style.paddingTop=`${(parseFloat(c.paddingTop)||0)+u}px`,n.style.paddingBottom=`${(parseFloat(c.paddingBottom)||0)+u}px`),e.offsetWidth;let d=()=>{tt.get(n)===d&&(tt.delete(n),n.style.paddingLeft=r,n.style.paddingRight=i,n.style.paddingTop=a,n.style.paddingBottom=s)};return tt.set(n,d),d}var rt=0,$=null;function it(e,t,r){let i=Ne();return e.setAttribute(n.viewTransition,t),Ze(e,r.preset),r.useCrossfade&&e.setAttribute(n.crossfade,``),i&&e.setAttribute(n.viewTransitionIsolate,``),ue(),++rt}function at(t,n){n===rt&&($&&$.el!==t&&$.el.style.removeProperty(`view-transition-name`),t.style.setProperty(`view-transition-name`,e,`important`),$={el:t,owner:n})}function ot(e,t){$?.el===e&&$.owner===t&&(e.style.removeProperty(`view-transition-name`),$=null)}function st(e,t){t===rt&&(e.removeAttribute(n.viewTransition),e.removeAttribute(n.crossfade),e.removeAttribute(n.viewTransitionPreset),e.removeAttribute(n.viewTransitionIsolate))}function ct(e){let t=null,n=()=>{if(!t)return;let n=t.namedTarget();if(!n)return;let r=e();c(r.activeItemElementRef.current,r.itemMorphElementsRef.current,r.destinationMorphElementRef.current)!==n&&t.transition.skipTransition?.()},r=async()=>{let{decodeMaxWait:n,onBeforeOpenRef:r,beforeOpenAbortRef:a,triggerAt:o,triggerMorphElementsRef:l,activeItemElementRef:d,itemMorphElementsRef:f,openingTriggerIndexRef:p,openingTriggerElementRef:m,closeGenRef:g,commitPrepare:_,commitReveal:v,commitAbortPrepare:y}=e(),b=document.documentElement,S=g.current,C=ne(`open`),w=new AbortController;a.current=w;let T=p.current,E=m.current??o(T)?.element,D=E?i(E,l.current):null,O=Ge(E?.dataset.crossfade,`opening`),k=D?Xe(D):null;(0,x.flushSync)(_);let A=!1;if(n>0){let t=d.current,r=t?u(t,f.current):null;if(Ue(r)&&(await He(r,n),A=!0,e().closeGenRef.current!==S)){a.current===w&&(a.current=null),C();return}}let j=r.current;if(j){let t=d.current,n=c(t,f.current,e().destinationMorphElementRef.current);try{await j({destination:n,signal:w.signal}),A=!0}catch{a.current===w&&(a.current=null),e().closeGenRef.current===S&&(0,x.flushSync)(y),C();return}if(a.current===w&&(a.current=null),e().closeGenRef.current!==S){C();return}if(w.signal.aborted){(0,x.flushSync)(y),C();return}}else a.current===w&&(a.current=null);if(Ve()&&(await Be(),A=!0,e().closeGenRef.current!==S)||s()&&(await h(A?1:2),e().closeGenRef.current!==S)){C();return}let M=d.current,N=c(M,f.current,e().destinationMorphElementRef.current),P=!!D&&We(N),F=P?Xe(N):null,I=it(b,`opening`,{useCrossfade:!P||O,preset:e().transitionPreset});P&&at(D,I);let L=null,R=null,z=Pe(()=>{P&&ot(D,I),(0,x.flushSync)(v);let t=d.current;if(P&&rt===I){let n=c(t,f.current,e().destinationMorphElementRef.current);n&&(at(n,I),R=n,L=nt(n))}t&&t.setAttribute(`data-skip-fade`,``)});P&&Te(z,{from:k,to:F},D);let B={transition:z,namedTarget:()=>R};t=B,z.finished.finally(()=>{if(t===B&&(t=null),C(),L?.(),L=null,R&&ot(R,I),st(b,I),e().closeGenRef.current!==S)return;let n=e();n.scrollTriggerOnOpenComplete(),n.onOpenComplete()})},a=()=>{let t=e().closeGenRef.current,n=ne(`close`);s()?requestAnimationFrame(()=>{e().closeGenRef.current===t?l(t,n):n()}):l(t,n)},l=(t,n)=>{let{scrollTriggerIntoView:r,triggerAt:a,resolveCloseTriggerIndex:s,triggerMorphElementsRef:l,activeItemElementRef:u,itemMorphElementsRef:f,destinationMorphElementRef:p,commitClose:m}=e(),h=document.documentElement,g=u.current,_=c(g,f.current,p.current),v=a(s()),y=v?.element,S=y?i(y,l.current):null,C=!!S&&!!_,w=!C||v?.standIn||Ge(y?.dataset.crossfade,`closing`),T=C?Xe(_):null,E=C?Xe(S):null,D=it(h,`closing`,{useCrossfade:w,preset:e().transitionPreset});if(o()){let t=e().activeZoomRef.current;t&&t.getZoom()>1&&t.reset(!0)}let O=null;C&&(O=nt(_),at(_,D));let k=Pe(()=>{O?.(),O=null,C&&ot(_,D),(0,x.flushSync)(m);let e=d(r,`onClose`);e&&b(y,e),C&&at(S,D)});C&&Te(k,{from:T,to:E},S),k.finished.finally(()=>{n(),O?.(),O=null,C&&ot(S,D),st(h,D),e().closeGenRef.current===t&&e().onCloseComplete(y)})};return{open:r,close:a,skipOpenIfActiveItemChanged:n}}var lt=`data-ramka-lightbox-vt-styles`;function ut(){let r=n.viewTransition,i=n.viewTransitionIsolate,a=n.crossfade,o=t,s=y.default,c=`::view-transition-group(${e})`,l=`::view-transition-old(${e})`,u=`::view-transition-new(${e})`,d=`var(${o.vtDuration}, ${s.duration}ms)`,f=`var(${o.vtEasing}, ${s.cssEasing})`,p=`var(${o.vtCrossfadeCloseEasing}, ${s.cssCrossfadeCloseEasing})`,m=`var(${o.vtRootEasing}, ${s.cssRootEasing})`,h=`calc(${d} * 0.48)`;return`
/* Isolate the lightbox morph from the rest of the page. startViewTransition
   captures the WHOLE document, so any consumer element carrying its own
   view-transition-name would be lifted into a separate group and painted on
   the VT layer over the backdrop. Neutralize every name while the morph runs;
   the morph target re-declares its name inline with !important, which
   outranks this author-!important rule on specificity.

   Armed via its own attribute \u2014 NOT ${r} \u2014 and only when the page actually
   declares foreign names (see vt-name-isolation.ts). Flipping a root
   attribute that a universal descendant rule keys on invalidates style for
   the entire document \u2014 at 20k elements that's a ~120ms restyle at capture
   and another ~60ms at teardown, in every engine. Pages with no names to
   neutralize (the overwhelmingly common case) skip that bill entirely. */
:root[${i}] * {
  view-transition-name: none !important;
}

${Object.entries(y).map(([e,t])=>`
:root[${n.viewTransitionPreset}="${e}"]::view-transition {
  ${o.vtDuration}: ${t.duration}ms;
  ${o.vtEasing}: ${t.cssEasing};
  ${o.vtCrossfadeCloseEasing}: ${t.cssCrossfadeCloseEasing};
  ${o.vtRootEasing}: ${t.cssRootEasing};
}`).join(`
`)}

/* Hard-cut snapshot opacities, by phase (see the hard-cut rules below and
   applyMorphState for the rationale). Published on the ::view-transition
   pseudo instead of inline on <html> \u2014 see the preset-timing comment above.
   Under crossfade the opacity vars are inert anyway (the crossfade rules
   override the consuming 'opacity' declarations with 'revert !important'),
   so they can be keyed on the phase attribute alone. */
:root[${r}]::view-transition {
  ${o.morphOldOpacity}: 1;
}

:root[${r}="opening"]::view-transition {
  ${o.morphNewOpacity}: 1;
}

:root[${r}="closing"]::view-transition {
  ${o.morphNewOpacity}: 0;
}

/* The morph-target hide rule (opacity zero plus its during-VT transition
   kill) is NOT in this sheet: it must exist before any morph runs \u2014 a page
   that server-renders an open lightbox has a morph target but no transition
   yet \u2014 so Lightbox.Trigger delivers it eagerly. See morph-target-hide.ts. */

@media (prefers-reduced-motion: no-preference) {
  /* Root snapshot cross-fade \u2014 the page-behind transition. Kept as a SINGLE
     root group: WebKit rasterizes each named group on the CPU. Lightbox
     chrome (thumbnails, zoom controls) fades with this snapshot \u2014 never as
     its own fullscreen named group. */
  :root[${r}]::view-transition-old(root),
  :root[${r}]::view-transition-new(root) {
    animation-duration: ${d};
    animation-timing-function: ${m};
  }

  /* The group owns clipping for the whole transition. Its border-radius is
     animated only by the composited morph (passed in as values, never via
     vars on <html> \u2014 those restyle the whole document in WebKit); the stock
     fallback morph keeps square corners. */
  ${c} {
    overflow: hidden;
    animation-duration: ${d};
    animation-timing-function: ${f};
    animation-fill-mode: both;
    z-index: 2;
  }

  /* Hard-cut default (Trigger omits crossfade). Cover keeps same-image crops
     coherent; kill the UA dissolve and drive opacity from library vars. */
  ${l},
  ${u} {
    object-fit: cover;
    width: 100%;
    height: 100%;
    animation: none !important;
    mix-blend-mode: normal;
  }

  ${l} {
    opacity: var(${o.morphOldOpacity}, 1);
  }

  ${u} {
    opacity: var(${o.morphNewOpacity}, 0);
  }

  /* Dissolve path (Trigger crossfade): restore the UA fade, plus-lighter
     blend, fill so circular triggers don't balloon under cover. Re-timed to
     the preset vars so the dissolve runs on the morph's clock (the UA
     default would end at 250ms, mid-morph). Open uses the morph ease-out so
     the destination appears promptly while the group grows; close uses a
     modest ease-out (not the morph curve \u2014 that flashes a stretched trigger
     in the first frames, and a strong ease-in holds the item too long).
     Both phases share one complementary 1\u21920 / 0\u21921 pair on a shorter window
     so the outgoing snapshot is gone before the size settle (a face or +N
     overlay must not ghost until t=1). Do not delay one snapshot relative
     to the other \u2014 that leaves a window where opacities no longer sum to 1.

     Fill-mode both: the UA fades run with fill none, so a finished fade
     snaps the old snapshot back to its base opacity of 1 \u2014 and the
     composited group replacement can outlive the fades by a frame (its
     animations attach one style flush later), which painted a fully-opaque
     trigger snapshot blended over the item for that frame. Holding the end
     state closes the gap. */
  :root[${a}]${l},
  :root[${a}]${u} {
    object-fit: fill;
    mix-blend-mode: plus-lighter;
    animation: revert !important;
    animation-duration: ${h} !important;
    animation-timing-function: ${f} !important;
    animation-fill-mode: both !important;
    opacity: revert;
  }

  :root[${r}="closing"][${a}]${l},
  :root[${r}="closing"][${a}]${u} {
    animation-timing-function: ${p} !important;
  }
}
`}function dt(){_(lt,ut,!0)}var ft=8,pt=2;function mt(e,t,n){let r=0,i=0,a=null,o=()=>{if(t.aborted)return;r+=1;let s=e()?.getBoundingClientRect();s&&(i=a&&s.top===a.top&&s.left===a.left&&s.width===a.width&&s.height===a.height?i+1:0,a=s),i>=pt||r>=ft?n():requestAnimationFrame(o)};requestAnimationFrame(o)}export{ct as createViewTransitionMorph,dt as ensureVtStructuralStyles,mt as waitForStableTrigger};