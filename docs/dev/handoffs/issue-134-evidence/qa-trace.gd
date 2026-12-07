extends SceneTree
## Run from a disposable copy of the pre-change model with its class_name removed.
## Point QA_DRIVE_MODEL to the reference file (absolute path).
const Drive = preload("res://scripts/driving/drive_model.gd")
const Cars = preload("res://scripts/vehicles/car_catalog.gd")
func _initialize():
    var cases := 0
    for car in Cars.ORDER:
        for mode in [Cars.MODE_ARCADE_PLUS, Cars.MODE_REAL_POWER]:
            var old = load(OS.get_environment("QA_DRIVE_MODEL")).new()
            var current = Drive.new()
            Cars.configure_model(old,car,mode)
            Cars.configure_model(current,car,mode)
            for i in 14400:
                var steer := sin(i*0.0045)*0.85
                var gas := 0.92 if i%1450 < 1130 else 0.0
                var brake := 1.0 if i%1450 > 1180 else 0.0
                var hand := 1.0 if i%900 < 36 else 0.0
                for m in [old,current]:
                    m.step(1.0/240,steer,gas,brake,hand)
                for key in ["position","velocity","heading","yaw_rate","rear_traction","steering_angle","drift_angle"]:
                    if old.get(key) != current.get(key):
                        printerr("Mismatch ",car," ",mode," ",i," ",key)
                        quit(1)
                        return
            cases += 1
    print("PASS: ",cases," car/mode cases x 14400 substeps; exact equality for 7 drive-state fields vs QA 634836da")
    quit()
