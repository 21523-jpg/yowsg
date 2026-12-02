
<!DOCTYPE html>
<html>
<head>
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Zombie Survival Apocalypse</title>
<style>
*{box-sizing:border-box}
body{margin:0;background:#080d0a;color:white;font-family:Arial;text-align:center}
h1{color:#8cff58;letter-spacing:3px}
#hud{display:flex;justify-content:center;gap:22px;flex-wrap:wrap;padding:10px;font-weight:bold}
canvas{background:#17251b;border:3px solid #6d9850;max-width:96vw;cursor:crosshair}
#menu{position:fixed;inset:0;background:rgba(0,0,0,.94);display:flex;align-items:center;justify-content:center;z-index:5}
.panel{background:#172319;border:2px solid #8cff58;padding:35px;border-radius:12px;max-width:420px}
button{background:#355b30;color:white;border:1px solid #8cff58;padding:12px 18px;margin:5px;cursor:pointer;font-weight:bold}
button:hover{background:#60964c}
#help{color:#aaa;font-size:13px}
</style>
</head>
<body>

<h1>🧟 ZOMBIE SURVIVAL</h1>

<div id="hud">
 <span>❤️ Health: <b id="health">100</b></span>
 <span>☠️ Kills: <b id="kills">0</b></span>
 <span>🌊 Wave: <b id="wave">1</b></span>
 <span>🔫 Weapon: <b id="weapon">Pistol</b></span>
 <span>🔋 Ammo: <b id="ammo">12/12</b></span>
</div>

<canvas id="game" width="900" height="600"></canvas>

<p id="help">WASD = Move | Mouse = Aim | Click = Shoot | R = Reload | 1, 2, 3 = Change Weapon</p>

<div id="menu">
 <div class="panel">
  <h1 id="menuTitle">ZOMBIE APOCALYPSE</h1>
  <p id="menuText">Survive the zombie outbreak. Fight through endless waves and see how long you can last.</p>
  <button onclick="startGame()">START SURVIVING</button>
  <p style="color:#aaa">Good luck. You'll need it.</p>
 </div>
</div>

<script>
const canvas=document.getElementById("game");
const ctx=canvas.getContext("2d");

const W=900,H=600;

let player,zombies,bullets,particles,obstacles;
let keys={},mouse={x:450,y:300,down:false};
let running=false,score=0,wave=1,health=100;
let spawnLeft=0,spawnTimer=0,lastShot=0;
let currentWeapon=0,reloading=false,reloadEnd=0;
let lastTime=0,damageCooldown=0;
let message="",messageEnd=0;

const weapons=[
 {name:"Pistol",mag:12,ammo:12,damage:35,rate:280,reload:1000,spread:.035,speed:11,count:1},
 {name:"Rifle",mag:30,ammo:30,damage:22,rate:105,reload:1500,spread:.055,speed:14,count:1},
 {name:"Shotgun",mag:6,ammo:6,damage:17,rate:650,reload:1600,spread:.32,speed:10,count:7}
];

function reset(){
 player={x:450,y:300,r:15,speed:3.5};
 zombies=[];bullets=[];particles=[];
 score=0;wave=1;health=100;
 spawnLeft=7;spawnTimer=0;
 currentWeapon=0;reloading=false;
 damageCooldown=0;
 weapons.forEach(w=>w.ammo=w.mag);
 obstacles=[
 {x:110,y:100,w:100,h:55},
 {x:690,y:110,w:110,h:65},
 {x:350,y:450,w:130,h:65},
 {x:150,y:400,w:65,h:80},
 {x:650,y:380,w:90,h:55}
 ];
 updateHUD();
}

function startGame(){
 reset();
 running=true;
 document.getElementById("menu").style.display="none";
 lastTime=performance.now();
 requestAnimationFrame(loop);
}

function endGame(){
 running=false;
 document.getElementById("menu").style.display="flex";
 document.getElementById("menuTitle").textContent="GAME OVER";
 document.getElementById("menuText").textContent=
 "You survived until wave "+wave+" and defeated "+score+" zombies!";
 document.querySelector("#menu button").textContent="PLAY AGAIN";
}

function updateHUD(){
 document.getElementById("health").textContent=Math.max(0,Math.ceil(health));
 document.getElementById("kills").textContent=score;
 document.getElementById("wave").textContent=wave;
 document.getElementById("weapon").textContent=weapons[currentWeapon].name;
 let w=weapons[currentWeapon];
 document.getElementById("ammo").textContent=w.ammo+"/"+w.mag+(reloading?" (RELOADING)":"");
}

function setWeapon(n){
 if(n<0||n>=weapons.length)return;
 currentWeapon=n;reloading=false;updateHUD();
}

function reload(){
 let w=weapons[currentWeapon];
 if(reloading||w.ammo===w.mag)return;
 reloading=true;
 reloadEnd=performance.now()+w.reload;
 updateHUD();
}

function shoot(){
 let now=performance.now(),w=weapons[currentWeapon];
 if(!running||reloading||w.ammo<=0||now-lastShot<w.rate)return;
 lastShot=now;w.ammo--;
 let angle=Math.atan2(mouse.y-player.y,mouse.x-player.x);

 for(let i=0;i<w.count;i++){
  let a=angle+(Math.random()-.5)*w.spread;
  bullets.push({
   x:player.x+Math.cos(a)*20,
   y:player.y+Math.sin(a)*20,
   vx:Math.cos(a)*w.speed,
   vy:Math.sin(a)*w.speed,
   damage:w.damage,
   life:75
  });
 }
 updateHUD();
}

function spawnZombie(){
 let side=Math.floor(Math.random()*4);
 let x=side===0?0:side===1?W:Math.random()*W;
 let y=side===2?0:side===3?H:Math.random()*H;
 zombies.push({
  x,y,r:14+Math.random()*5,
  hp:wave>3?65+wave*8:45+wave*5,
  speed:0.65+Math.random()*.45+wave*.055,
  type:Math.random()
 });
}

function circleRect(x,y,r,o){
 let cx=Math.max(o.x,Math.min(x,o.x+o.w));
 let cy=Math.max(o.y,Math.min(y,o.y+o.h));
 return Math.hypot(x-cx,y-cy)<r;
}

function blocked(x,y,r){
 return obstacles.some(o=>circleRect(x,y,r,o));
}

function movePlayer(dt){
 let dx=0,dy=0;
 if(keys.w||keys.arrowup)dy--;
 if(keys.s||keys.arrowdown)dy++;
 if(keys.a||keys.arrowleft)dx--;
 if(keys.d||keys.arrowright)dx++;
 let d=Math.hypot(dx,dy)||1;
 dx=dx/d*player.speed*dt;
 dy=dy/d*player.speed*dt;
 if(!blocked(player.x+dx,player.y,player.r))player.x+=dx;
 if(!blocked(player.x,player.y+dy,player.r))player.y+=dy;
 player.x=Math.max(player.r,Math.min(W-player.r,player.x));
 player.y=Math.max(player.r,Math.min(H-player.r,player.y));
}

function update(dt,now){
 movePlayer(dt);

 if(reloading&&now>=reloadEnd){
  weapons[currentWeapon].ammo=weapons[currentWeapon].mag;
  reloading=false;updateHUD();
 }

 if(mouse.down)shoot();

 if(spawnLeft>0){
  spawnTimer-=dt;
  if(spawnTimer<=0){
   spawnZombie();
   spawnLeft--;
   spawnTimer=Math.max(20,750-wave*25);
  }
 }

 if(spawnLeft===0&&zombies.length===0){
  wave++;
  spawnLeft=7+wave*3;
  spawnTimer=600;
  message="WAVE "+wave;
  messageEnd=now+1600;
  updateHUD();
 }

 bullets.forEach((b,i)=>{
  b.x+=b.vx*dt;b.y+=b.vy*dt;b.life-=dt;
  if(b.life<=0||b.x<0||b.x>W||b.y<0||b.y>H||blocked(b.x,b.y,3)){
   bullets.splice(i,1);
  }
 });

 zombies.forEach((z,i)=>{
  let dx=player.x-z.x,dy=player.y-z.y;
  let d=Math.hypot(dx,dy)||1;
  let vx=dx/d*z.speed*dt,vy=dy/d*z.speed*dt;

  if(!blocked(z.x+vx,z.y,z.r))z.x+=vx;
  if(!blocked(z.x,z.y+vy,z.r))z.y+=vy;

  if(d<z.r+player.r+3&&now>damageCooldown){
   health-=10;
   damageCooldown=now+500;
   updateHUD();
   if(health<=0)endGame();
  }

  bullets.forEach((b,j)=>{
   if(Math.hypot(b.x-z.x,b.y-z.y)<z.r+4){
    z.hp-=b.damage;
    bullets.splice(j,1);
    for(let k=0;k<4;k++)particles.push({
     x:z.x,y:z.y,vx:(Math.random()-.5)*3,
     vy:(Math.random()-.5)*3,life:20
    });
    if(z.hp<=0){
     zombies.splice(i,1);
     score++;updateHUD();
    }
   }
  });
 });

 particles.forEach((p,i)=>{
  p.x+=p.vx*dt;p.y+=p.vy*dt;p.life-=dt;
  if(p.life<=0)particles.splice(i,1);
 });
}

function draw(){
 ctx.fillStyle="#1b2b1c";
 ctx.fillRect(0,0,W,H);

 // Ground details
 ctx.strokeStyle="#263d27";
 ctx.lineWidth=1;
 for(let x=0;x<W;x+=50){
  for(let y=0;y<H;y+=50){
   ctx.strokeRect(x,y,50,50);
  }
 }

 // Obstacles
 obstacles.forEach(o=>{
  ctx.fillStyle="#514b38";
  ctx.fillRect(o.x,o.y,o.w,o.h);
  ctx.strokeStyle="#9a8051";
  ctx.lineWidth=3;
  ctx.strokeRect(o.x,o.y,o.w,o.h);
  ctx.fillStyle="#766b4e";
  ctx.fillRect(o.x+8,o.y+8,o.w-16,8);
 });

 // Zombies
 zombies.forEach(z=>{
  ctx.fillStyle=z.type>.7?"#a5b64b":"#689b42";
  ctx.beginPath();
  ctx.arc(z.x,z.y,z.r,0,Math.PI*2);
  ctx.fill();
  ctx.fillStyle="#1b2615";
  ctx.fillRect(z.x-6,z.y-4,4,4);
  ctx.fillRect(z.x+3,z.y-4,4,4);
  ctx.fillStyle="#c5d08b";
  ctx.fillRect(z.x-5,z.y+5,10,3);
 });

 // Bullets
 bullets.forEach(b=>{
  ctx.fillStyle="#ffe58a";
  ctx.beginPath();
  ctx.arc(b.x,b.y,4,0,Math.PI*2);
  ctx.fill();
 });

 // Particles
 particles.forEach(p=>{
  ctx.fillStyle="#a7cf6c";
  ctx.fillRect(p.x,p.y,3,3);
 });

 // Player aim
 let angle=Math.atan2(mouse.y-player.y,mouse.x-player.x);
 ctx.strokeStyle="#c5c5c5";
 ctx.lineWidth=7;
 ctx.beginPath();
 ctx.moveTo(player.x,player.y);
 ctx.lineTo(player.x+Math.cos(angle)*32,player.y+Math.sin(angle)*32);
 ctx.stroke();

 // Player
 ctx.fillStyle="#16bde1";
 ctx.beginPath();
 ctx.arc(player.x,player.y,player.r,0,Math.PI*2);
 ctx.fill();
 ctx.fillStyle="white";
 ctx.beginPath();
 ctx.arc(player.x+Math.cos(angle)*6,player.y+Math.sin(angle)*6,4,0,Math.PI*2);
 ctx.fill();

 // Wave message
 if(performance.now()<messageEnd){
  ctx.fillStyle="white";
  ctx.font="bold 40px Arial";
  ctx.textAlign="center";
  ctx.fillText(message,W/2,80);
 }
 ctx.textAlign="left";
}

function loop(now){
 if(!running)return;
 let dt=Math.min((now-lastTime)/16.67,2);
 lastTime=now;
 update(dt,now);
 if(!running)return;
 draw();
 requestAnimationFrame(loop);
}

window.addEventListener("keydown",e=>{
 let k=e.key.toLowerCase();
 keys[k]=true;
 if(k==="r")reload();
 if(k==="1")setWeapon(0);
 if(k==="2")setWeapon(1);
 if(k==="3")setWeapon(2);
});
window.addEventListener("keyup",e=>keys[e.key.toLowerCase()]=false);

canvas.addEventListener("mousemove",e=>{
 let r=canvas.getBoundingClientRect();
 mouse.x=(e.clientX-r.left)*W/r.width;
 mouse.y=(e.clientY-r.top)*H/r.height;
});
canvas.addEventListener("mousedown",()=>mouse.down=true);
window.addEventListener("mouseup",()=>mouse.down=false);

reset();
</script>
</body>
</html>
.
