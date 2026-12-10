(function () {
  "use strict";
  const $ = id => document.getElementById(id);
  const base = "assets/sprint6/";
  const listen = (ids, fn) => {
    ids.split(" ").forEach(id => $(id).addEventListener("input", fn));
    fn();
  };
  let timer;
  document.querySelectorAll("[data-copy]").forEach(btn => {
    btn.onclick = async () => {
      const source = $(btn.dataset.copy);
      try {
        await navigator.clipboard.writeText(source.textContent);
        $("toast").textContent = "Скопировано";
      } catch {
        const range = document.createRange();
        range.selectNodeContents(source);
        const selection = window.getSelection();
        selection.removeAllRanges();
        selection.addRange(range);
        $("toast").textContent = "Текст выделен. Нажмите Ctrl+C или Cmd+C.";
      }
      clearTimeout(timer);
      timer = setTimeout(() => { $("toast").textContent = ""; }, 2800);
    };
  });

  // Миниатюра на обложке использует изображения из проекта.
  const art = {};
  let stage = 3, seed = 42;
  const random = start => () => ((start = (Math.imul(start, 1664525) + 1013904223) >>> 0) / 4294967296);
  function farm() {
    const ctx = $("farm").getContext("2d");
    ctx.imageSmoothingEnabled = false;
    const rand = random(910);
    const rect = (x,y,w,h,c) => { ctx.fillStyle = c; ctx.fillRect(x,y,w,h); };
    const stamp = (key,x,y) => ctx.drawImage(art[key],x,y);
    rect(0,0,240,132,"#1b457d");
    for (let i=0;i<140;i++) rect(Math.floor(rand()*240),Math.floor(rand()*132),4,1,"#32629d");
    for (let x=0;x<24;x++) {
      const edge = [4,2,1,1][Math.min(x,23-x)] || 0;
      rect(x*10,edge*8+7,10,122-edge*16,"#113647");
      rect(x*10,edge*8+3,10,119-edge*16,"#68c599");
      rect(x*10,edge*8+6,10,113-edge*16,"#318875");
    }
    for(let i=0;i<380;i++) rect(16+Math.floor(rand()*208),16+Math.floor(rand()*94),2,2,i%2?"#297767":"#4ca481");
    rect(10,47,220,11,"#debf84");
    for(const x of [46,102,151,192]) rect(x,38,10,12,"#debf84");
    rect(102,55,10,64,"#debf84");
    rect(106,85,113,10,"#debf84");
    for(let i=0;i<90;i++) rect(12+Math.floor(rand()*212),48+Math.floor(rand()*9),2,1,"#bd925f");
    ["house","workshop","bunker","factory"].forEach((key,i)=>stamp(key,[35,91,140,181][i],11));
    for (let y=0;y<3;y++) for(let x=0;x<4;x++) {
      rect(22+x*18,63+y*17,17,16,"#66402d");
      rect(22+x*18,63+y*17,17,13,"#a96540");
      stamp("crop_stage_"+stage,23+x*18,61+y*17);
    }
    stamp("terminal",126,64);
    stamp("belt",158,64);
    stamp("factory",190,64);
    for(const [x,y] of [[17,28],[72,19],[117,10],[218,25],[9,76],[116,93],[172,95],[213,93]]) {
      rect(x+5,y+11,4,10,"#543548");
      rect(x,y+6,14,10,"#144953");
      rect(x+2,y+2,10,11,"#156257");
      rect(x+4,y,6,8,"#75d278");
      rect(x+2,y+6,4,4,"#75d278");
    }
    $("stage").textContent = "Кукуруза · стадия " + stage + " из 4";
  }
  function noise() {
    const ctx = $("noise").getContext("2d");
    const n = Number($("step").value);
    const rand = random(seed);
    ctx.fillStyle="#172b50";
    ctx.fillRect(0,0,128,128);
    ctx.imageSmoothingEnabled = false;
    ctx.drawImage(art.workshop, 0,0,128,128);
    ctx.globalAlpha = 1-n/30;
    for(let y=0;y<128;y+=2) for(let x=0;x<128;x+=2) {
      ctx.fillStyle = "hsl("+Math.floor(rand()*360)+" 52% "+Math.floor(rand()*100)+"%)";
      ctx.fillRect(x,y,2,2);
    }
    ctx.globalAlpha = 1;
    $("seedText").textContent = "Seed " + seed;
    $("stepText").textContent = n + " из 30";
    $("noiseText").textContent = n<8 ? "Преобладает шум. Попробуйте различить силуэт." : n<23 ? "Проступают крупные пятна крыши и стен." : "Теперь можно проверить контуры и мелкие детали.";
  }
  Promise.all(["house","workshop","bunker","factory","terminal","belt", ...[1,2,3,4].map(i=>"crop_stage_"+i)].map(key=>{
    const img = art[key] = new Image();
    img.src = base + key + ".png";
    return img.decode();
  })).then(()=>{
    farm();
    $("grow").onclick = () => { stage = stage%4+1; farm(); };
    listen("step", noise);
    $("seed").onclick = () => { seed++; noise(); };
  });

  const audio = $("player");
  audio.preservesPitch = false;
  function wave() {
    const ctx = $("wave").getContext("2d");
    const pos = audio.currentTime / audio.duration || 0;
    ctx.clearRect(0,0,960,144);
    window.kvWaves[$("track").value].forEach((v,i)=>{
      const h = Math.max(1, v*70);
      ctx.fillStyle = i/240 < pos ? "#effe74" : "#8bd7fd";
      ctx.fillRect(i*4,72-h,3,2*h);
    });
    ctx.fillStyle="#effe74";
    ctx.fillRect(pos*957,0,3,144);
  }
  audio.ontimeupdate = wave;
  audio.onloadedmetadata = wave;
  $("track").onchange = ()=>{
    audio.src = $("wav").href = base+$("track").value+".wav";
    audio.playbackRate = Number($("speed").value);
    wave();
  };
  $("speed").onchange = ()=> { audio.playbackRate = Number($("speed").value); };
  $("repeat").onclick = ()=>{ audio.currentTime = 0; audio.play(); };
  wave();

  listen("model frame mood",()=>{
    const pony = $("model").selectedIndex === 0;
    const prefix = pony ? "score_9, score_8_up, score_7_up, score_6_up, score_5_up, score_4_up, rating_safe, source_furry" : "furry art, anthro fox, red fur, solo";
    $("prompt").textContent = [prefix,"adult red fox mechanic, fully clothed, blue work jacket, yellow patch on left sleeve",$("frame").value,$("mood").value,"flat illustration, simple pale background"].join(", ");
    $("settings").textContent = pony ? "Pony V6 XL · 1024×1024 · Clip skip 2. Сначала попробуйте без негативного запроса." : "SD 1.5 · 512×704 · CFG 7 · DPM++ 2M Karras. Попробуйте исключить low quality, blurry.";
  });
  listen("sprite smooth grid back",()=>{
    const name = $("sprite").value;
    const item = ["corn","patch"].includes(name);
    const w = item?15:32, h = item?16:32;
    $("big").src = $("small").src = $("png").href = base+name+".png";
    $("big").style.imageRendering = $("smooth").checked?"auto":"pixelated";
    $("zoom").classList.toggle("grid",$("grid").checked);
    $("zoom").style.setProperty("--cell",100/w+"% "+100/h+"%");
    $("zoom").style.background = {check:"",light:"#fff",dark:"#142242"}[$("back").value];
    $("dimensions").textContent = name+".png · "+w+"×"+h+" пикселей · "+(item?"предмет":"постройка");
  });

  let manifest;
  listen("fault",()=>{
    const fault = $("fault").value;
    const rows = [
      ["buildings/terminal",32,32,fault==="size"?24:32,true],
      ["crops/crop_stage_3",15,16,fault==="missing"?null:15,true],
      ["items/patch",15,16,15,fault!=="empty"]
    ];
    $("report").replaceChildren();
    manifest = rows.map(([id,w,h,width,visible])=>{
      const result = !width?"Нет файла":width!==w?"Получено "+width+"×"+h:!visible?"Все пиксели прозрачны":"Готово";
      const row = document.createElement("div");
      const name = document.createElement("b");
      name.textContent = id+".png";
      const info = document.createElement("span");
      info.textContent = "Нужно "+w+"×"+h+" · "+result;
      row.append(name,info);
      $("report").append(row);
      return {path:"res://assets/sprites/"+id+".png",expected:[w,h],actual:width?[width,h]:null,visible:width?visible:null,result};
    });
  });
  $("export").onclick = ()=>{
    const a = document.createElement("a");
    a.download = "kv-demo-manifest.json";
    a.href = URL.createObjectURL(new Blob([JSON.stringify({demo:true,assets:manifest},null,2)],{type:"application/json"}));
    a.click();
    setTimeout(()=>URL.revokeObjectURL(a.href),1500);
  };

  const files = [false,false,false];
  const disk = msg => {
    const i = $("storage").selectedIndex;
    $("disk").textContent = msg + (files[i]?" Файл на месте.":" Файла нет.") + " " + [
      "Слой переживает остановку и запуск того же контейнера, но удаляется вместе с экземпляром.",
      "Новый экземпляр подключает тот же именованный том.",
      "Файл хранится на хосте и виден при повторном подключении папки."
    ][i];
  };
  $("storage").onchange = ()=>disk("Выбрано другое хранилище.");
  $("saveFile").onclick = ()=>{ files[$("storage").selectedIndex]=true; disk("Запись завершена."); };
  $("restart").onclick = ()=>disk("Тот же контейнер снова работает.");
  $("recreate").onclick = ()=>{ files[0]=false; disk("Создан новый контейнер."); };
  disk("Сначала запишите preview.png.");

  function trace(id, steps, stop) {
    $(id).replaceChildren(...steps.map((step,i)=>{
      const li = document.createElement("li");
      li.className = i===stop?"fail":i>stop?"idle":"pass";
      li.textContent = (i===stop?"× ":i>stop?"— ":"✓ ")+step;
      return li;
    }));
  }
  function network() {
    const port = $("port").checked;
    const target = $("address").value;
    const issue = !port?"Порт 18086 закрыт. Соединение не дошло до Caddy, кода HTTP нет.":
      $("address").selectedIndex?"502 · localhost внутри web указывает на сам web. На его порту 8000 никто не слушает.":
      !$("net").checked?"502 · В этой схеме без общей сети web не может найти api по имени.":
      !$("api").checked?"502 · Сервис api остановлен. Прокси не получил ответ.":"200 · Сервис api вернул данные терминала через web.";
    const stop = !port?1:issue.startsWith("502")?3:4;
    trace("route",["Браузер","127.0.0.1:18086","web:80",target],stop);
    $("diagnosis").textContent = issue;
    const url = $("request").value;
    const proxy = url.startsWith("/api/");
    const missing = url.includes("missing");
    const dest = proxy?url.slice(4):"/srv"+url;
    const blocked = !port || (proxy && stop===3);
    const status = blocked?issue:missing?"404 · Сервер доступен, но файла по этому пути нет.":proxy?"200 · Получен JSON из каталога api.":"200 · PNG прочитан с диска web. Состояние api не влияет на ответ.";
    trace("path",[url,"Хост :18086",proxy?"handle_path /api/*":"file_server",proxy?target+dest:dest],blocked?stop:missing?3:4);
    $("response").textContent = status;
  }
  listen("port net api address request",network);
  $("resetNet").onclick = ()=>{
    ["port","net","api"].forEach(id=>{ $(id).checked=true; });
    $("address").selectedIndex=0;
    network();
  };

  const key = "kernel-valley-sprint6-practice-v1";
  const checks = Array.from(document.querySelectorAll("#practice input"));
  function progress(save) {
    const values = checks.map(c=>c.checked);
    const done = values.filter(Boolean).length;
    $("count").textContent = done+" из "+checks.length;
    document.querySelector("#practice progress").value = done;
    if(save) try { localStorage.setItem(key,JSON.stringify(values)); }
    catch { $("persistence").textContent = "Хранилище недоступно. Отметки видны до закрытия страницы."; }
  }
  try {
    const saved = JSON.parse(localStorage.getItem(key));
    if(Array.isArray(saved)) checks.forEach((c,i)=>{ c.checked=saved[i]===true; });
  } catch { /* При повреждении данных начинаем с пустого списка. */ }
  checks.forEach(c=>{ c.onchange=()=>progress(true); });
  progress(false);
})();
