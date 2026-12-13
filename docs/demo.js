"use strict";
const $=s=>document.querySelector(s);
const steps=[
 ["home","Первая поездка","Нажмите «На линию» на телефоне. Пройдите путь от первого заказа до чаевых прямо в браузере.","На линию"],
 ["offer","Новый заказ","До пассажира полкилометра. В игре есть 15 секунд на решение. Здесь таймер остановлен, чтобы вы успели всё рассмотреть.","Принять заказ"],
 ["pickup","К пассажиру","Следуйте по игровому GPS к Key Lento Mini-Mart. Телефон в игре можно свернуть.","Подъехать"],
 ["stop","Вы на месте","Зелёная подсказка означает, что до точки меньше 16 метров. Остановитесь и оставьте пассажиру проход к двери.","Остановиться"],
 ["board","Посадка","Пассажир идёт к машине. В двухместном авто он садится справа от водителя. Как только он сядет, GPS покажет путь до бара.","Начать поездку"],
 ["drive","В пути","До зоны высадки осталось 40 метров. Езжайте плавно. Повреждения и резкие манёвры могут снизить оценку.","Подъехать к цели"],
 ["exit","Высадка","Вы у The Rusty Anchor. Остановите машину и дайте пассажиру выйти. После этого появится чек.","Посмотреть чек"],
 ["receipt","Пять звёзд!","Пассажир оставил $2 чаевых. В игре деньги поступают на счёт персонажа или в кошелёк.","Посмотреть доход"],
 ["income","Доход за смену","Здесь хранятся последние 30 оплаченных поездок текущей сессии. Нажмите на поездку, чтобы снова открыть чек.","В профиль"],
 ["profile","Ваш профиль","Здесь можно поменять тариф и послушать сигнал. Рейтинг в игре учитывает до 100 последних оценок.","Сначала"]
];
let index=0, paid=false, sound=true, eco=false, currentEco=false;
const bell=$("#bell");
function ring(){
  if(!sound)return;
  bell.currentTime=0;
  bell.play().catch(()=>{});
}
function toggle(){
  sound=!sound;
  if(!sound)bell.pause();
  $("#audio").setAttribute("aria-pressed",String(sound));
  $("#audio").setAttribute("aria-label",sound?"Выключить звук":"Включить звук");
  $("#zones").classList.toggle("silent",!sound);
}
function zone(label,x,y,w,h,fn){
  const button=document.createElement("button");
  button.setAttribute("aria-label",label); button.title=label;
  Object.assign(button.style,{left:x/4.1+"%",top:y/8.38+"%",width:w/4.1+"%",height:h/8.38+"%"});
  button.onclick=fn;
  $("#zones").append(button);
}
function show(i){
  index=i;
  const [phase,title,copy,action]=steps[i];
  if(i>=1&&i<=6){paid=false;currentEco=eco}
  if(i===7)paid=true;
  const page=phase==="profile"&&!paid?"new":phase==="income"&&!paid?"empty":!i&&paid?"paid":phase;
  const reduced=i===9?eco:currentEco;
  const file=(reduced&&page!=="empty"&&page!=="home"?"eco-":"")+page;
  $("#screen").src="img/"+file+".png";$("#screen").alt=title;
  $("#title").textContent=title;
  $("#copy").textContent=(!paid&&i===8)?"Пока поездок нет. Выйдите на линию, чтобы выполнить первый заказ.":copy;
  $("#prev").disabled=!i;
  $("#next").textContent=action+" →";
  document.querySelectorAll(".steps button").forEach((el,k)=>{
    el.classList.toggle("active",i===k);
    el.setAttribute("aria-current",i===k?"step":"false");
  });
  const zones=$("#zones");
  zones.replaceChildren();zones.classList.toggle("profile",i===9);
  if(!i){
    zone(action,98,527,214,89,next);
    zone("Доход",163,76,151,73,()=>show(8));
    zone("Профиль",318,76,64,73,()=>show(9));
  }else if(i===1){
    zone(action,19,710,372,89,next);
    ring();
  }else if(i<7){
    zone(action,22,675,366,80,next);
    if(i<6)zone("Отменить заказ",70,758,270,48,reset);
  }else if(i===7)zone("На главную",25,714,360,80,()=>show(0));
  else if(i===8&&paid)zone("Открыть чек",20,379,370,102,()=>show(7));
  if(i===9){
    for(const n of [0,1])zone(n?"Комфорт":"Эконом",43+n*161,292,161,68,()=>{eco=!n;show(9)});
    zone("Звук заказов",45,500,320,55,toggle);
    zone("Прослушать сигнал",45,567,320,69,ring);
  }
  if(i===0||i>=8){
    ["Главная","Доход","Профиль"].forEach((name,n)=>zone(name,12+129*n,721,129,85,()=>show([0,8,9][n])));
  }
  if(i!==1&&i!==9)bell.pause();
}
function reset(){paid=false;currentEco=eco;show(0)}
function next(){if(index===9)reset();else show(index+1)}
function prev(){if(index===8&&!paid)show(0);else if(index>0)show(index-1)}
steps.forEach((step,i)=>{
  const button=document.createElement("button");
  button.title=step[1];button.setAttribute("aria-label",step[1]);
  button.onclick=()=>{if(i===0)reset();else{paid=i>=7;show(i)}};
  $(".steps").append(button);
});
$("#next").onclick=next;
$("#prev").onclick=prev;
$("#audio").onclick=toggle;
document.addEventListener("keydown",event=>{
  if(event.key==="ArrowRight"||(event.key==="Enter"&&event.target===document.body))next();
  if(event.key==="ArrowLeft")prev();
  if(event.key==="Escape")reset();
});
show(0);
