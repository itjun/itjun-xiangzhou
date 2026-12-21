// 用第三稿的全图坐标铺路。红色通道是石路，绿色是土路，蓝色记录河岸距离。
// 仅改变道路、河道或门口位置时需要重画。游戏运行不依赖 Node。
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const source = fs.readFileSync(new URL('../godot/game/catalog.gd', import.meta.url), 'utf8');
function rows(key) {
  const block = source.split('const ' + key + ' := ')[1].split(/\n(?:const|#|$)/)[0];
  return JSON.parse(block);
}
const paths = [];
function road(width, d, dirt = false) {
  const col = dirt ? '#00ff00' : '#ff0000';
  paths.push(`<path d="${d}" stroke="${col}" stroke-width="${width}" stroke-linejoin="round" stroke-linecap="round" fill="none"/>`);
}
function square(x,y,w,h,dirt) {
  paths.push(`<ellipse cx="${x}" cy="${y}" rx="${w}" ry="${h}" fill="${dirt?'#00ff00':'#ff0000'}"/>`);
}
// 南坡的果园小路、菜地和通往庄园的坡道
road(16,'M108 868 Q73 842 78 802 T139 755 Q219 730 252 780 T374 794',true);
road(12,'M79 813 Q134 850 209 829 T258 745 Q227 712 176 691 T139 755',true);
road(12,'M36 725 Q105 729 164 686 C211 649 234 583 321 573',true);
road(10,'M81 809 Q34 782 51 711 T91 604 L142 567',true);
road(11,'M139 755 Q146 681 205 686 T314 719 Q344 713 390 731',true);
road(9,'M108 868 Q145 919 190 879 L208 829',true);
road(13,'M79 812 Q80 848 94 876 Q96 900 111 901 L139 904 M94 876 L110 868',true);
square(93,875,16,15,true);
// 沿山脚从果园进庄园，河谷南北各留一条贯通的小路。
road(12,'M139 755 C169 694 111 649 142 567 Q161 537 180 516',true);
road(12,'M209 829 C269 808 294 780 314 719 Q349 690 378 683',true);
road(13,'M321 573 C295 537 303 474 348 355');
road(11,'M457 310 C400 293 312 315 278 254',true);
// 风车小径、麦田、山脚
road(20,'M161 314 Q121 261 189 222 Q254 184 194 128 Q155 95 115 117 L70 159',true);
road(14,'M62 96 Q42 138 75 165 T118 201 L194 128 Q207 76 304 98 L345 47',true);
road(12,'M75 164 L118 201 Q151 218 189 222 M191 128 Q294 177 300 106',true);
road(12,'M167 300 L278 254 Q331 225 321 175 T304 98',true);
road(15,'M194 128 Q287 211 350 164 T501 87 Q559 70 607 112 L651 106',true);
road(10,'M344 166 Q377 238 456 188 L520 174',true);
// 东岸的山林遗迹、岸上码头和林间便道
road(15,'M1212 264 Q1165 213 1216 163 L1276 175 Q1340 168 1367 123 T1466 97',true);
road(11,'M1164 87 Q1199 163 1263 132 T1367 123 L1417 176 Q1441 230 1356 278',true);
road(10,'M1279 174 L1333 234 L1365 278 Q1306 315 1254 275',true);
road(13,'M1457 443 Q1492 546 1433 581 Q1398 610 1424 647 T1481 743 Q1458 791 1429 839',true);
road(13,'M1271 540 Q1237 601 1328 632 T1467 564',true);
road(10,'M1232 677 Q1261 651 1300 677 L1422 650',true);
// 西城和花园庄园
road(18,'M161 314 Q132 337 194 356 T348 355 L457 310 L588 315');
road(14,'M161 314 Q85 293 57 355 T98 385 Q159 351 197 358');
road(12,'M98 385 Q61 511 139 554 T246 573 L321 573 L385 531');
road(15,'M227 432 L246 476 Q246 544 253 566 Q276 604 328 607 L400 630');
road(11,'M246 476 Q173 467 148 494 L135 425 Q164 395 227 432 L267 404 L289 369');
road(11,'M246 476 Q335 469 337 510 Q338 556 305 573 M148 493 Q170 527 247 522 L335 510');
road(13,'M188 354 L167 409 M349 355 Q323 406 375 427 L405 461 L385 532 Q387 579 413 599');
// 钟楼的长阶、两侧回旋坡道
road(21,'M685 481 Q660 426 630 384 L700 290 Q723 260 763 207 L762 132');
road(14,'M349 355 L417 256 Q371 215 440 164 L496 100 L575 125 Q621 144 652 106 L762 132 Q893 163 913 94 L963 110 Q945 165 972 225 L1021 264');
road(12,'M457 310 L483 267 Q470 218 456 188 L441 164 M456 188 Q545 156 593 197 L652 106');
road(13,'M593 197 Q592 256 545 279 L588 317 L700 290 L793 286 Q812 225 848 209 Q898 196 937 178 L972 225');
road(11,'M762 132 L704 183 L654 204 L593 197 M764 132 Q789 194 849 209');
road(13,'M417 256 L484 267 L545 279 M439 167 Q521 151 516 232 L562 256');
road(16,'M762 208 Q748 247 826 244 L904 270 Q963 296 1021 264');
// 集市环道与店铺背街
road(18,'M385 532 Q422 507 425 444 L486 444 Q558 485 609 462 L685 481 Q740 514 793 475 L884 456 L945 471 L1014 521');
road(15,'M545 425 Q630 384 672 407 L782 430 Q835 466 793 515 T682 554 Q605 540 573 507 T545 425');
road(13,'M355 355 L375 427 L425 444 L487 392 L551 386 L630 384');
road(12,'M456 310 Q424 351 487 392 L486 444 L451 512 L519 565 L576 510');
road(11,'M550 386 L589 316 M547 387 L545 426 L486 444 M406 462 L461 566 L519 565');
road(14,'M793 286 L850 362 L927 372 Q952 409 945 471 L922 554 T842 605');
road(13,'M793 286 L722 361 Q728 388 781 431 L857 365 M904 270 L949 337 L929 372 L996 393');
road(11,'M759 484 L849 551 L922 554 L1014 521 M795 475 Q833 408 906 408 L940 421');
road(12,'M1018 265 Q992 316 998 392 L1000 450 L1015 521 Q1057 562 976 614 L947 681');
// 红瓦街和车站外环
road(20,'M685 481 Q705 534 653 596 Q620 664 640 740 L692 814 L710 890');
road(16,'M321 573 Q331 646 378 683 T460 724 L554 736 L640 740 L790 703 L846 632 Q889 625 948 681');
road(12,'M379 683 L396 632 L478 598 L520 566 L600 602 L654 596 Q714 600 792 516');
road(11,'M477 598 L493 665 Q536 688 591 659 L640 655 L717 626 Q801 581 846 632');
road(11,'M554 713 L592 657 L598 603 M493 666 L461 724 Q513 770 474 809');
road(18,'M108 868 Q214 923 340 835 L399 764 L460 724 M379 684 L399 764 L475 810 L556 783 Q635 753 692 814');
road(12,'M332 832 L410 837 L475 809 L552 869 Q618 915 710 890 Q785 884 810 839 T904 787 L948 681');
road(12,'M556 782 L553 868 M690 814 L782 794 L789 702 M782 794 L810 837 L894 872 L943 842');
road(11,'M638 655 Q699 699 785 703 M719 624 L787 703 L893 729 L948 681');
// 四桥接到水车坊、木料场和乐园
road(19,'M1015 264 L1207 264 Q1262 262 1314 304 T1444 360 L1460 443 Q1398 456 1405 491 L1297 414 L1220 342 L1207 264');
road(11,'M993 393 L1179 393 L1221 342 L1315 304 L1376 388 L1460 443');
road(22,'M1010 521 L1209 521 Q1265 487 1296 414 L1193 415 L1179 393');
road(14,'M1177 394 L1189 472 L1210 521 Q1200 569 1243 607 T1177 681 L947 681');
road(13,'M1210 521 L1271 540 L1361 529 L1405 491 L1460 443 M1361 530 L1376 603 L1244 607');
road(15,'M1177 681 Q1186 741 1270 771 Q1315 809 1359 764 Q1436 744 1435 686 L1376 603');
road(15,'M1177 682 Q1212 645 1264 684 T1359 764 L1383 837 Q1327 878 1232 818 T1177 682');
road(12,'M1435 685 L1353 689 L1263 683 M1383 837 L1436 825 L1482 742');
for (const [i,[,x,y]] of rows('ZONES').entries()) {
  const [rx,ry]=[[21,25],[9,14],[14,16],[15,20],[13,14],[22,23],[13,17],[19,21],[10,11],[21,24],[13,17],[24,25]][i];
  square(x,y,rx,ry,[1,4,6].includes(i));
}
for (const [i,[,x,y]] of rows('HOUSES').entries()) square(x,y,i===0?8:17,i===0?8:16,i<2);
const scale = 3, width=1536*scale, height=1024*scale;
const svg = `<svg width="${width}" height="${height}" viewBox="0 0 1536 1024"><rect width="1536" height="1024" fill="black"/>${paths.join('')}</svg>`;
// 先合并所有路面再圆滑内角。单条描边的 round 只能处理外角，
// 岔路间仍会留下尖锐的草地。窄路保留完整的路心，河岸独立绘制。
const pixels = await sharp(Buffer.from(svg)).removeAlpha().blur(10).raw().toBuffer();
for (let i=0; i<pixels.length; i+=3) {
  const total=pixels[i]+pixels[i+1];
  if (!total) continue;
  const coverage=Math.max(0, Math.min(1, (total-82)/72));
  const area=Math.round(255*coverage*coverage*(3-2*coverage));
  pixels[i]=Math.round(area*pixels[i]/total);
  pixels[i+1]=area-pixels[i];
}
const river = rows('RIVER');
for(let j=0;j<height;j++){
  const y=(j+0.5)/scale;
  const k=river.findIndex(([,v])=>v>=y);
  const [x0,y0]=river[k-1], [x1,y1]=river[k];
  const center=x0+(x1-x0)*(y-y0)/(y1-y0);
  const radius=26+3.8*Math.sin(y*0.06)+3.5*Math.sin(y*0.025);
  for(let i=0;i<width;i++){
    const offset=Math.abs(center-(i+0.5)/scale)-radius;
    pixels[(j*width+i)*3+2] = Math.min(255,Math.max(0,Math.round(128-12*offset)));
  }
}
await sharp(pixels,{raw:{width,height,channels:3}}).png().toFile(
  fileURLToPath(new URL('../godot/art/terrain/roads.png',import.meta.url))
);
