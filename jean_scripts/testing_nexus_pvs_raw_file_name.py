import os
import h5py

nexus_ccd = "/SNS/VENUS/IPTS-35825/nexus/VENUS_24671.nxs.h5"
nexus_tof = "/SNS/VENUS/IPTS-37432/nexus/VENUS_24704.nxs.h5"
nexus_ikonxl_ct = "/SNS/VENUS/IPTS-37493/nexus/VENUS_15805.nxs.h5"

assert os.path.exists(nexus_ccd) or os.path.exists(nexus_tof) or os.path.exists(nexus_ikonxl_ct)

# +
for _nexus in [nexus_ccd, nexus_tof, nexus_ikonxl_ct]:
    if not os.path.exists(_nexus):
        print(f"{_nexus} does not exist")
        continue
    
    print(f"Reading {_nexus}")
    
    with h5py.File(_nexus, 'r') as hdf5_data:
        image_file_path = hdf5_data["entry"]["DASlogs"]["BL10:Exp:IM:ImageFilePath"]['value'][-1][0].decode("utf8")
        print(f"{image_file_path =}")

        list_image_file_path = hdf5_data["entry"]["DASlogs"]["BL10:Exp:IM:ImageFilePath"]['value'][:]
        print(f"{list_image_file_path = }")
        
        print(f"")