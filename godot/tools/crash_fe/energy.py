# energy.py RUNDIR T.json: work the crash has taken at each stored depth, J per kg of car, from the run's time history:
# what the moving side has lost in speed, that is folded metal and the rubbing of the folds on each other and on the
# obstacle. So a test at the speed of the run stops at the depth of the run. The press is driven: there it is the
# energy stored and rubbed off in the car.
import numpy as np, csv, json, os, subprocess, sys
CAR = 1611.0   # kg, the model with what mass scaling adds
def take(run, t, depth, keys, case='front', speed=0.0):
    if not os.path.exists(run + '/Z350T01.csv'): subprocess.run([os.environ['OC'] + '/exec/th_to_csv_linux64_gf', 'Z350T01'], cwd=run, stdout=subprocess.DEVNULL)
    r = list(csv.reader(open(run + '/Z350T01.csv'))); col = [x.strip() for x in r[0]]; h = np.array([[float(x) for x in q] for q in r[1:] if len(q) == len(col)])
    of = lambda name: h[:, col.index(name)]
    ke = of('KINETIC ENERGY'); car = CAR if case in ('side', 'press') else 2 * ke[0] / speed ** 2
    work = (of('INTERNAL ENERGY') + of('CONTACT ENERGY') if case == 'press' else ke[0] - ke) / car
    depth = np.asarray(depth, float); im = int(np.argmax(depth)); d = np.maximum.accumulate(depth[:im + 1]); fine = np.linspace(0, t[im], 400)
    e = np.maximum.accumulate(np.interp(fine, h[:, 0], work)); x = np.maximum.accumulate(np.interp(fine, t[:im + 1], d)); return [round(float(v), 2) for v in np.interp(keys, x, e)]
def by_work(depth, work, keys):   # falls: what the floor has lost
    im = int(np.argmax(depth)); return [round(float(v), 2) for v in np.interp(keys, np.maximum.accumulate(depth[:im + 1]), work[:im + 1])]
if __name__ == '__main__':
    j = json.load(open(sys.argv[2])); j['take'] = by_work(j['depth'], j['work'], j['keys']) if j['case'] == 'drop' else take(sys.argv[1], np.array(j['t']), j['depth'], j['keys'], j['case'], j['speed']); json.dump(j, open(sys.argv[2], 'w')); print(sys.argv[2], list(zip(np.round(j['keys'], 3).tolist(), j['take'])))
