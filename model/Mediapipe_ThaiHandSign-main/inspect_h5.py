import h5py

for f in ["action2.h5", "actions.h5", "actions3.h5"]:
    print("=====", f)
    with h5py.File(f, "r") as h:
        print("top-level keys:", list(h.keys()))
        print("มี model_config (เซฟทั้งโมเดล):", "model_config" in h.attrs)

        def show(name, obj):
            if isinstance(obj, h5py.Dataset) and "optimizer" not in name.lower():
                print(" ", name, obj.shape)

        h.visititems(show)