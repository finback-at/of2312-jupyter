FROM opencfd/openfoam-default:2312
ENV DEBIAN_FRONTEND=noninteractive
USER root
RUN mv /etc/apt/sources.list.d/openfoam.list /etc/apt/sources.list.d/openfoam.list.bak
RUN apt-get update && \
    apt-get install -y locales vim less tree
RUN localedef -f UTF-8 -i ja_JP ja_JP.UTF-8
ENV LANG=ja_JP.UTF-8 \
    LANGUAGE=ja_JP:ja \
    LC_ALL=ja_JP.UTF-8 \
    TZ=JST-9

# OpenModelica (release)
RUN apt-get install -y ca-certificates curl gnupg && \
    curl -fsSL http://build.openmodelica.org/apt/openmodelica.asc | \
    gpg --dearmor -o /usr/share/keyrings/openmodelica-keyring.gpg && \
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/openmodelica-keyring.gpg] \
    https://build.openmodelica.org/apt jammy release" | \
    tee /etc/apt/sources.list.d/openmodelica.list && \
    apt-get update && \
    apt-get install -y openmodelica && \
    apt-get clean

# JupyterLab
RUN apt-get install -y nodejs npm python3-pip && \
    apt-get clean && \
    chown 1000:1000 /home/openfoam && \
    pip install jupyter jupyterlab
USER sudofoam
ENV HOME=/home/openfoam
WORKDIR /home/openfoam
RUN echo "#!/usr/bin/bash" > start.sh && \
    echo "cd /home/openfoam/workspace" >> start.sh && \
    echo "jupyter lab --no-browser --ip=0.0.0.0 --port=8888 --NotebookApp.token=''" >> start.sh && \
    chmod +x start.sh 

# gnuplot-qt gfortran octave PyFoam
USER root
RUN apt-get install -y gnuplot-qt gfortran octave python-is-python3 && apt-get clean
RUN pip install -U pip && \
    pip install numpy scipy matplotlib pandas nodejs sympy pyxel openpyxl \
    bash_kernel gnuplot_kernel octave_kernel PyFoam ompython \
    cython docutils line_profiler ipdb mercurial pytest xlsxwriter vtk \
    xlwt xlrd zeroconf twisted pyQt5
USER sudofoam
WORKDIR /home/openfoam
ENV HOME=/home/openfoam \
    PATH=${PATH}:/home/openfoam/.local/bin \
    OCTAVE_EXECUTABLE=octave
RUN mkdir OpenFOAM && \
    mkdir foam && \
    python -m bash_kernel.install --user && \
    python -m gnuplot_kernel install --user && \
    python -m octave_kernel install --user

# maxima
USER root
WORKDIR /root
RUN apt-get install -y sbcl texinfo rlwrap libczmq-dev && \
    apt-get clean && \
    curl -OL https://sourceforge.net/projects/maxima/files/Maxima-source/5.48.1-source/maxima-5.48.1.tar.gz && \
    tar zxvf maxima-5.48.1.tar.gz && \
    cd maxima-5.48.1 && \
    ./configure --enable-sbcl && \
    make -j && \
    make install && \
    cd .. && rm -rf maxima-5.48.1  maxima-5.48.1.tar.gz
# maxima-jupyter
USER sudofoam
ENV HOME=/home/openfoam
WORKDIR /home/openfoam
RUN curl -kLO https://beta.quicklisp.org/quicklisp.lisp && \
    sbcl --non-interactive --load quicklisp.lisp \
    --eval "(quicklisp-quickstart:install)" \
    --eval "(ql-util:without-prompting (ql:add-to-init-file))" && \
    git clone https://github.com/robert-dodier/maxima-jupyter.git && \
    cd maxima-jupyter && \
    maxima --batch-string="load(\"load-maxima-jupyter.lisp\"); jupyter_install();" && \
    cd .. && rm -rf maxima-jupyter quicklisp.lisp
# wxmaxima 
USER root
RUN apt-get install -y wxmaxima fonts-jsmath libcanberra-gtk3-module yaru-theme-icon && \
    apt-get clean && \
    chmod a-x /usr/bin/maxima
ENV NO_AT_BRIDGE=1

# paraview
USER root
RUN apt-get install -y git cmake build-essential libgl1-mesa-dev libxt-dev \
    libqt5x11extras5-dev libqt5help5 qttools5-dev qtxmlpatterns5-dev-tools \
    libqt5svg5-dev python3-dev libopenmpi-dev libtbb-dev \
    ninja-build qtbase5-dev qtchooser qt5-qmake qtbase5-dev-tools && \
    apt-get clean 
WORKDIR /root    
RUN git clone https://gitlab.kitware.com/paraview/paraview.git && \
    mkdir paraview_build && \
    cd paraview && \ 
    git checkout v6.0.0 && \
    git submodule update --init --recursive && \
    cd ../paraview_build && \
    cmake -GNinja -DPARAVIEW_USE_PYTHON=ON -DPARAVIEW_USE_MPI=ON \
    -DVTK_SMP_IMPLEMENTATION_TYPE=TBB -DCMAKE_BUILD_TYPE=Release ../paraview && \
    ninja && \
    ninja install && \
    cd .. && \
    rm -rf paraview paraview_build

# R
USER root
RUN apt-get update -qq && \
    apt-get  install -y --no-install-recommends software-properties-common dirmngr && \ 
    wget -qO- https://cloud.r-project.org/bin/linux/ubuntu/marutter_pubkey.asc | tee -a /etc/apt/trusted.gpg.d/cran_ubuntu_key.asc && \
    add-apt-repository "deb https://cloud.r-project.org/bin/linux/ubuntu $(lsb_release -cs)-cran40/" && \
    apt-get update && \
    apt-get install -y --no-install-recommends r-base && \
    R -e "install.packages('IRkernel')"
USER sudofoam
RUN R -e "IRkernel::installspec()"
# Julia
WORKDIR /home/openfoam
RUN curl -fsSL https://install.julialang.org | sh -s -- --yes
RUN echo "using Pkg" > pkg.jl && \ 
    echo "Pkg.add(\"IJulia\")" >> pkg.jl && \
    echo "Pkg.add(\"PyPlot\")" >> pkg.jl && \
    /home/openfoam/.juliaup/bin/julia pkg.jl && \
    rm pkg.jl
ENV PATH=${PATH}:/home/openfoam/.juliaup/bin

# Scilab
USER root
WORKDIR /opt
ENV PATH=$PATH:/opt/scilab-2025.1.0/bin \
    SCILAB_EXECUTABLE=scilab-adv-cli
RUN wget https://www.scilab.org/download/2025.1.0/scilab-2025.1.0.bin.x86_64-linux-gnu.tar.xz && \
    xz -dc scilab-2025.1.0.bin.x86_64-linux-gnu.tar.xz | tar xvf - && \
    rm scilab-2025.1.0.bin.x86_64-linux-gnu.tar.xz && \
    pip install scilab_kernel
USER sudofoam
RUN python -m scilab_kernel install --user

WORKDIR /home/openfoam/workspace    
#CMD ["-c","/home/sudofoam/start.sh"]
CMD ["-c","/home/openfoam/start.sh"]

