"""Writes assets/food/foods.json from the USDA National Nutrient Database for
Standard Reference, Release 28 (public domain). Values are per 100 g.

    python tool/food/build_foods.py path/to/ABBREV.txt

ABBREV.txt is in the USDA's "sr28abbr" download and in the npm package
fda-nutrient-database. Portions are ours: a usual amount to start from.
"""
import json
import pathlib
import sys

# USDA number: (name shown, usual portion in grams)
FOODS = {
    # Protein
    '05064': ('Chicken breast, roasted, no skin', 120),
    '05098': ('Chicken thigh, roasted, no skin', 120),
    '05711': ('Turkey breast, roasted', 120),
    '23563': ('Beef mince, 10% fat, grilled', 120),
    '13455': ('Beef sirloin, lean, grilled', 120),
    '17014': ('Lamb leg, lean, roasted', 120),
    '17169': ('Goat, roasted', 120),
    '10061': ('Pork tenderloin, lean, roasted', 120),
    '01129': ('Egg, hard-boiled', 100),
    '01124': ('Egg white, raw', 100),
    '15237': ('Salmon, cooked', 120),
    '15121': ('Tuna, canned in water, drained', 100),
    '15262': ('Tilapia, cooked', 120),
    '15088': ('Sardines, canned in oil, drained', 90),
    '15016': ('Cod, cooked', 120),
    '15151': ('Prawns, cooked', 100),
    '14066': ('Whey protein powder', 30),
    '14067': ('Soy protein powder', 30),
    '16160': ('Tofu, firm', 120),
    # Dairy
    '01077': ('Milk, whole', 250),
    '01079': ('Milk, 2% fat', 250),
    '01085': ('Milk, skimmed', 250),
    '01256': ('Greek yoghurt, plain, fat free', 170),
    '01293': ('Greek yoghurt, plain, whole milk', 170),
    '01116': ('Yoghurt, plain, whole milk', 170),
    '01009': ('Cheddar cheese', 30),
    '01015': ('Cottage cheese, 2% fat', 150),
    # Beans
    '16070': ('Lentils, cooked', 180),
    '16081': ('Mung beans, cooked', 180),
    '16015': ('Black beans, cooked', 180),
    '16043': ('Pinto beans, cooked', 180),
    '16033': ('Red kidney beans, cooked', 180),
    '16057': ('Chickpeas, cooked', 180),
    '16063': ('Black-eyed peas, cooked', 180),
    '16109': ('Soybeans, cooked', 150),
    '11305': ('Green peas, cooked', 100),
    # Starches
    '20045': ('White rice, cooked', 200),
    '20037': ('Brown rice, cooked', 200),
    '08120': ('Oats, dry', 60),
    '20320': ('Maize flour, whole grain, dry', 100),
    '18075': ('Wholemeal bread', 70),
    '18069': ('White bread', 60),
    '28306': ('Chapati', 70),
    '20125': ('Wholewheat pasta, cooked', 200),
    '20321': ('Pasta, cooked', 200),
    '20137': ('Quinoa, cooked', 185),
    '20029': ('Couscous, cooked', 160),
    '20032': ('Millet, cooked', 180),
    '11367': ('Potatoes, boiled, no skin', 200),
    '11510': ('Sweet potato, boiled', 200),
    '09278': ('Plantain, cooked', 150),
    '11602': ('Yam, cooked', 200),
    # Fruit
    '09040': ('Banana', 120),
    '09003': ('Apple', 180),
    '09202': ('Orange', 140),
    '09176': ('Mango', 165),
    '09226': ('Papaya', 150),
    '09326': ('Watermelon', 200),
    '09266': ('Pineapple', 165),
    '09316': ('Strawberries', 150),
    '09037': ('Avocado', 100),
    '09421': ('Dates, medjool', 48),
    '09298': ('Raisins', 30),
    # Vegetables
    '11457': ('Spinach, raw', 60),
    '11233': ('Kale, raw', 60),
    '11162': ('Collard greens, cooked', 130),
    '11109': ('Cabbage, raw', 90),
    '11090': ('Broccoli, raw', 90),
    '11124': ('Carrots, raw', 80),
    '11529': ('Tomatoes, raw', 120),
    '11282': ('Onions, raw', 60),
    '11278': ('Okra, raw', 100),
    # Fats, nuts and sugar
    '12061': ('Almonds', 30),
    '12087': ('Cashews', 30),
    '12155': ('Walnuts', 30),
    '16087': ('Peanuts, raw', 30),
    '16098': ('Peanut butter, smooth', 32),
    '12006': ('Chia seeds', 15),
    '04053': ('Olive oil', 14),
    '04506': ('Sunflower oil', 14),
    '01001': ('Butter', 14),
    '19296': ('Honey', 21),
    '19335': ('Sugar', 10),
}

rows = {}
for line in open(sys.argv[1], encoding='latin-1'):
    cells = [c.strip('~') for c in line.rstrip('\r\n').split('^')]
    if cells[0] in FOODS:
        # 1 description, 3 kcal, 4 protein, 5 fat, 7 carbohydrate
        rows[cells[0]] = cells
        print(f'{FOODS[cells[0]][0]:36} {cells[1]}')
missing = FOODS.keys() - rows.keys()
assert not missing, missing

foods = [
    {'id': id, 'name': name, 'portion': portion, 'kcal': float(rows[id][3]),
     'protein': float(rows[id][4]), 'carbs': float(rows[id][7]), 'fat': float(rows[id][5])}
    for id, (name, portion) in FOODS.items()
]
out = pathlib.Path(__file__).parents[2] / 'assets/food/foods.json'
out.write_text('[\n' + ',\n'.join(' ' + json.dumps(f) for f in foods) + '\n]\n')
