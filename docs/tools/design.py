from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics as fm
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor
from reportlab.lib.pagesizes import A4,A3
from pathlib import Path
import pymupdf as pdf,math
for k,f in zip('rbem',['malgun','malgunbd','ariblk','consolab']):fm.registerFont(TTFont(k,'C:/Windows/Fonts/'+f+'.ttf'))
files=sorted(Path('screenshots').glob('*.png'))
out='generated/NeuralWorks_'
H=600*math.sqrt(2)
ink='#0b1728';mint='#5de6c5';teal='#007663';white='#f8fbff';gray='#43556a';gold='#ffce61';blue='#1571aa'
def start(name,size):
 global c,s
 c=canvas.Canvas(out+name+'.pdf',pagesize=size);s=size[0]/600;c.setTitle('NEURAL WORKS | '+name)
def box(x,y,w,h,color):
 c.setFillColor(HexColor(color));c.rect(x,H-y-h,w,h,fill=1,stroke=0)
def t(x,y,a,z=12,f='r',col=ink,right=False):
 w=fm.stringWidth(a,f,z)
 if right:x-=w
 if x+w>570: print('width',x+w,a)
 c.setFont(f,z);c.setFillColor(HexColor(col));c.drawString(x,H-y,a)
def pic(i,x,y,w,crop=None):
 a,b,d,e=crop or (0,0,640,360);k=w/(d-a)
 c.saveState();p=c.beginPath();p.rect(x,H-y-(e-b)*k,w,(e-b)*k);c.clipPath(p,stroke=0)
 c.drawImage(str(files[i-1]),x-a*k,H-y-(360-b)*k,640*k,360*k);c.restoreState()
def dot(x,y,r,col):
 c.setFillColor(HexColor(col));c.circle(x,H-y,r,fill=1,stroke=0)
def done(name,zoom):
 c.save();doc=pdf.open(out+name+'.pdf')
 for i,p in enumerate(doc):
  p.get_pixmap(matrix=pdf.Matrix(520/p.rect.width,520/p.rect.width)).save(f'generated/{name}{i}.png')
  if zoom:p.get_pixmap(matrix=pdf.Matrix(zoom,zoom)).save(out+name+'.png')
start('Poster',A3);c.scale(s,s);box(0,0,600,H,'#070e19')
for i in range(16,600,16):
 for j in range(16,850,16):dot(i,j,.52,'#223349')
t(35,43,'BUILD   /   WIRE   /   TRAIN',12,'m',mint);t(565,43,'신경망 조립 퍼즐    +    5개 미션',11,'b',white,1)
box(35,57,530,1,'#33505c')
for i in range(90,0,-1):
 a=(1-i/90)**3;dot(494,159,i,'#%02x%02x%02x'%(7+int(238*a),14+int(157*a),25+int(38*a)))
for r,col in [(43,'#70522c'),(41,'#372e26'),(34,'#f5ae42'),(29,gold),(21,'#fff0ae')]:dot(494,159,r,col)
dot(487,151,7,'#ffffff')
for i,col in enumerate([mint,'#42bdf9','#b48afa']):
 y=242+i*11;x=470+i*24
 c.setStrokeColor(HexColor(col));c.setLineWidth(1.6);c.bezier(339,H-y,414,H-y,x,H-y,x,H-205)
 dot(339,y,4,col);dot(x,205,3,col)
t(30,149,'NEURAL',85,'e',white);t(30,230,'WORKS',85,'e',mint)
t(35,307,'두 신호 중 하나만 켜진다면?',27,'b',white)
t(36,337,'뉴런을 연결해 두 신호가 서로 다를 때만 램프를 켜 보세요.',15,'r',mint)
box(34,368,532,300,'#326376');pic(5,35,369,530,(178,41,635,298))
t(35,689,'03  /  XOR',12,'m',gold);t(565,689,'실제 플레이 화면    ·    세 번째 테스트 진행 중',10,'b','#b5cadd',1)
t(35,741,'첫 배선부터 무늬를 구별하는 AI까지',22,'b',white)
t(35,770,'핀을 잇고, 숫자를 바꾸고, 직접 만든 회로가 정답을 찾는 순간을 확인하세요.',12,'r','#c9d8e6')
box(0,801,600,49,mint);t(35,831,'NeuralWorks.exe',16,'m');t(565,831,'실행 후  [작업대 시작]  클릭',14,'b',ink,1)
done('Poster',3)
start('Guide',A4)
def page(n,title,sub):
 c.scale(s,s);box(0,0,600,H,'#f8fafb');box(0,0,600,7,teal)
 t(34,39,'NEURAL WORKS',14,'e');t(566,39,'PLAYER GUIDE    /    0'+str(n),12,'m',teal,1)
 t(33,88,title,29,'b');t(35,115,sub,12,'r',gray)
 box(34,799,532,1,'#bbcbd2');t(34,823,'NEURAL WORKS    /    플레이 가이드',10,'b',gray);t(566,823,f'{n}   /   2',11,'m',teal,1)
def row(y,n,a,b):
 t(35,y,n,15,'m',teal);t(69,y,a,15,'b');t(69,y+22,b,12,'r',gray)
page(1,'첫 회로로 램프 켜기','Windows에서 NeuralWorks.exe를 열고 [작업대 시작]을 누르세요. Enter로도 시작할 수 있어요.')
pic(3,34,137,532)
t(34,455,'1장 통과 화면',11,'b',teal);t(117,455,'마지막 입력은 −1이에요. 램프가 꺼져 있어도 왼쪽에 2 / 2가 뜨면 성공입니다.',10.8,'r',gray)
row(496,'01','아래 부품함에서 세 부품을 클릭하세요.','신호 입력기, 출력 램프, 뉴런을 하나씩 놓으세요. 카드 몸통을 끌어 위치를 바꿀 수 있어요.')
row(558,'02','동그란 핀에서 다른 핀까지 마우스로 끌어 주세요.','신호 입력기 A에서 뉴런 in1로, 뉴런 z에서 출력 램프 x로 이으면 됩니다. B는 비워 두세요.')
row(620,'03','뉴런의 +와 −로 w1을 1.0, b를 0.0에 맞추세요.','w1은 입력에 곱하는 수, b는 그 뒤에 더하는 수예요. 지금은 입력값이 그대로 전달돼요.')
row(682,'04','R을 누르거나 위쪽 [실행]을 클릭하세요.','2를 넣으면 ON, −1을 넣으면 OFF가 정답이에요. 성공하면 왼쪽 아래 [다음 장]을 누르세요.')
box(34,734,532,46,'#ddf4ef');t(48,762,'값이 0이라면?',12,'b',teal);t(144,762,'램프는 문턱값을 넘어야 켜져요. 기본 문턱값은 0이라서 0이면 OFF예요.',11,'b')
c.showPage()
page(2,'다음 네 미션의 실마리','앞에서 만든 부품을 계속 쓰세요. 막히면 왼쪽의 [따라 하기]와 [힌트 보기]를 확인하세요.')
def hint(y,n,title,line1,line2):
 t(34,y,n,17,'m',teal);t(71,y,title,16,'b');t(71,y+22,line1,12,'r',gray);t(71,y+41,line2,12,'r',gray)
hint(159,'02','AND   두 신호가 모두 1일 때만 켜기','입력기 B를 뉴런 in2에 연결하세요. 두 입력이 모두 1일 때만 합이 0을 넘어야 해요.','한쪽만 1인데 켜진다면 편향 b를 조금 낮춰 보세요.')
hint(239,'03','XOR   두 신호가 다를 때만 켜기','뉴런과 활성화를 두 개씩 더 놓고, 새 뉴런 두 개에 각각 A와 B를 연결하세요.','각 뉴런의 z를 ReLU의 x에 잇고, 두 ReLU의 y를 기존 뉴런의 in1과 in2에 하나씩 이으세요.')
hint(319,'04','방향 필터   가로줄만 골라내기','패턴 입력기 P와 필터 P를 잇고, 필터 z를 램프 x에 꽂아 기존 선을 바꾸세요.','두 무늬 모두 가운데 칸이 켜져요. 세로줄에만 있는 위아래 칸의 가중치를 바꿔 보세요.')
hint(399,'05','학습기   대각선 무늬 알아보기','학습기 teach와 필터 learn을 잇고 필터에서 [가중치 초기화]를 누르세요.','[자동 학습]을 누르고 손실 곡선을 지켜보세요. 학습이 끝나면 R로 일곱 무늬를 검사하세요.')
pic(8,34,462,273,(206,84,632,311))
t(325,485,'5장 완료 화면',14,'b',teal)
for j,a in enumerate(['분홍색 선은 학습기가 필터의 값을','바꾸는 통로예요. 오른쪽 그래프는','학습 중 오차가 줄어드는 모습이에요.','','가중치를 다시 초기화한 뒤 GD와','Momentum의 학습 횟수를 비교해 보세요.']):t(325,508+j*17,a,11.3,'r',gray)
box(34,632,532,146,ink);t(50,660,'작업대에서 길을 잃었다면',15,'b',mint)
for j,(a,b) in enumerate([('선이 안 이어져요','모양이 같은 출력 핀과 입력 핀을 이으세요. 입력 하나에는 선 하나만 꽂혀요.'),('잘못 연결했어요','선은 우클릭으로 지워요. 부품은 선택한 뒤 Delete, 선택 취소는 Esc예요.'),('부품이 안 보여요','F로 전체 회로를 맞추세요. 빈 곳을 끌면 화면이 움직이고 휠로 크기를 조절해요.')]):
 t(50,691+31*j,a,11,'b',gold);t(155,691+31*j,b,10.5,'r',white)
done('Guide',0)


