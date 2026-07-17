import os
import h5py

# to activate python310
# > source /opt/anaconda/etc/profile.d/conda.sh
# > conda activate base
# > conda activate /SNS/users/j35/miniconda3/envs/python310

# +
# nexus = "/SNS/VENUS/IPTS-33699/nexus/VENUS_3673.nxs.h5ß"
nexus_ccd = "/SNS/VENUS/IPTS-35825/nexus/VENUS_24671.nxs.h5"
nexus_tof = "/SNS/VENUS/IPTS-37432/nexus/VENUS_24704.nxs.h5"

assert os.path.exists(nexus_ccd) or os.path.exists(nexus_tof)

def normalize_detector_name(name):
    return "_".join(name.split()).lower()


# +
with h5py.File(nexus_ccd, 'r') as hdf5_data:

    detector_name = hdf5_data["entry"]["DASlogs"]["BL10:Exp:Det"]['value_strings'][0][0].decode("utf8")
    detector_name = normalize_detector_name(detector_name)

    print(f"{detector_name = } of {nexus_ccd = }")


with h5py.File(nexus_tof, 'r') as hdf5_data:
    detector_name = hdf5_data["entry"]["DASlogs"]["BL10:Exp:Det"]['value_strings'][0][0].decode("utf8")
    detector_name = normalize_detector_name(detector_name)
    print(f"{detector_name = } of {nexus_tof = }")
