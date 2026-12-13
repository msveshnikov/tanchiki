import json
from pathlib import Path
levels=Path(__file__).resolve().parents[2]/'assets/levels'
layout=json.loads((levels/'valley_layout.json').read_text())
names=['Ветер','Липа','Тайфун','Сова','Оникс','Янтарь','Шорох','Корсар','Искра','Вулкан']
kinds=[1,2,0,1,0,1,0,2,0,1]
units=[dict(marker=i,name=n,kind=kinds[i],team=i//5,variant=i%5,role=['центр','левая','правая','обход','обход'][i%5]) for i,n in enumerate(names)]
assert len(units)==len(layout['markers'])==10
fx=[dict(kind='smoke',index=i) for i,it in enumerate(layout['instances']) if it['asset'] in ['manor','cottage'] and i%3==0]
(levels/'valley_population.json').write_text(json.dumps(dict(units=units,fx=fx),ensure_ascii=False,indent=1),encoding='utf8')

