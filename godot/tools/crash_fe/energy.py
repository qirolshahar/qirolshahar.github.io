# energy.py RUNDIR T.json: work the car has taken at each stored depth, J per kg of car, from the run's time history.
import numpy as np, csv, json, os, subprocess, sys
MASS = 1545.0
def take(run, t, depth, keys):
    if not os.path.exists(run + '/Z350T01.csv'): subprocess.run([os.environ['OC'] + '/exec/th_to_csv_linux64_gf', 'Z350T01'], cwd=run, stdout=subprocess.DEVNULL)
    r = list(csv.reader(open(run + '/Z350T01.csv'))); h = np.array([[float(x) for x in q[:3]] for q in r[1:] if len(q) == len(r[0])])
    depth = np.asarray(depth, float); im = int(np.argmax(depth)); d = np.maximum.accumulate(depth[:im + 1]); fine = np.linspace(0, t[im], 400)
    e = np.maximum.accumulate(np.interp(fine, h[:, 0], h[:, 1])) / MASS; x = np.maximum.accumulate(np.interp(fine, t[:im + 1], d)); return [round(float(v), 2) for v in np.interp(keys, x, e)]
def by_work(depth, work, keys):   # falls: what the floor has lost
    im = int(np.argmax(depth)); return [round(float(v), 2) for v in np.interp(keys, np.maximum.accumulate(depth[:im + 1]), work[:im + 1])]
if __name__ == '__main__':
    j = json.load(open(sys.argv[2])); j['take'] = by_work(j['depth'], j['work'], j['keys']) if j['case'] == 'drop' else take(sys.argv[1], np.array(j['t']), j['depth'], j['keys']); json.dump(j, open(sys.argv[2], 'w')); print(sys.argv[2], list(zip(np.round(j['keys'], 3).tolist(), j['take'])))
