%% driver_mode1_mode2.m
% Driver script for MODE1_MODE2 SPINS case
% 'mode1mode2.txt' contains list of cases to run
% with different parameters. This script makes the corresponding folders
% containing spins.conf files and the executables.
% Other m-files required: none

clearvars; close all;

test = true;                       % set to false to write data to disk

% Case independent parameters
% Spatial parameters
Lx = 6.4;
Ly = 0.1;
Lz = 0.4;
Nx = 4096;
Ny = 1;
Nz = 256;
min_x = 0.0;
min_y = 0.0;
min_z = 0.0;
% Expansion types
type_x = 'FREE_SLIP';
type_y = 'FOURIER';
type_z = 'FREE_SLIP';
mapped_grid = 'false';

% Physical parameters
g = 9.81;
rot_f = 0.0;
rho_0 = 1026.0; % TODO: Check
visco = 1.e-6;
kappa_rho = 2.e-7;
kappa_tracer = 2.e-7;

pert = 1.e-3;

%% These are specific to this experiment
delta_x = 0.04;
delta_rho = 0.02;
dye_halfwidth = 0.005;
% Temporal Parameters
plot_interval = 1;

% Filter Parameters
f_cutoff = 0.6;
f_order = 2.0;
f_strength = 20.0;

% Secondary diagnostics
compute_stresses_bottom = false;
compute_stresses_top = false;
% Case dependent parameters
par = readtable('mode1mode2.txt');     % this may not work for R2017b or later

cdir=pwd; % Remember directory script is run from
%% Loop through different cases
for numcase = height(par)
    casename = char(par.casename(numcase));

    %% Read in case dependent parameters here

    % Problem Parameters
    pyc_loc = par.pyc_loc(numcase);
    L1 = par.L1(numcase);
    L2 = par.L2(numcase);
    H1 = par.H1(numcase);
    H2 = par.H2(numcase);
    Lz = par.Lz(numcase);
    dye1_loc = par.dye1_loc(numcase);
    dye1_width = par.dye1_width(numcase);
    dye2_loc = par.dye2_loc(numcase);
    dye2_width = par.dye2_width(numcase);

    h_halfwidth = par.h_halfwidth(numcase);
    final_time = par.final_time(numcase);

    % Problem Topography Parameters
    x = Lx*(0.5:Nx-0.5)/Nx;     % free-slip in x
    if strcmpi(type_z, 'free_slip')
        z = Lz*(0.5:Nz-0.5)/Nz;     % free-slip in z
    elseif strcmpi(type_z, 'no_slip')
        N = Nz - 1;
        ztmp = cos(pi*(0:N)/N)';       % no-slip in z: size(z1d)==Nz+1
        z = flipud(0.5*Lz*(ztmp+1));    % so that z is in increasing order
    else
        error([type_z, ' Expansion in Z not configured'])
    end

    [xx,~] = meshgrid(x,z);	% 2D grid in Matlab's meshgrid format
    ii = repmat(0:Nz-1, Nx,1)';

    % set up Chebyshev in vertical
    zz = -cos(ii.*pi./(Nz-1));
    % Compute zgrid / topography
    %topo = hill_slope/2 *(hill_length + d*(log(2*cosh((xx - a1)/d)) - log(2*cosh((xx-a2)/d))));
    zg = min_z + 0.5*Lz*(1+zz);

    % Compute stratification
    rho1 = -0.5*delta_rho*tanh( (zg - (pyc_loc - H1))/h_halfwidth);
    rho2 = -0.5*delta_rho*tanh((zg-pyc_loc)/h_halfwidth);
    rho3 = -0.25*delta_rho* ( tanh((zg-pyc_loc + 0.5*H2)/h_halfwidth) + tanh((zg-pyc_loc - 0.5*H2)/h_halfwidth));

    filt1=0.5*(1 - tanh((xx-L1)/delta_x));
    filt2=0.5*(tanh((xx-L1)/delta_x) - tanh((xx-(Lx-L2))/delta_x));
    filt3=0.5*(1 + tanh((xx-(Lx-L2))/delta_x));

    rho = filt1.*rho1 + filt2.*rho2 + filt3.*rho3;

    % Compute dyes
    dye1 = 0.5*(tanh((xx-(dye1_loc-0.5*dye1_width))/dye_halfwidth)...
        - tanh((xx - (dye1_loc+0.5*dye1_width))/dye_halfwidth));

    dye2 = 0.5*(tanh((xx - (dye2_loc-0.5*dye2_width))/dye_halfwidth)...
        - tanh((xx - (dye2_loc+0.5*dye2_width))/dye_halfwidth));

    % Compute initial velocity
    u = zeros(size(xx));
    w = zeros(size(xx));

    if test     % plot initial density configuration
        %figure(numcase);
        figure('menubar','none','numbertitle','off','Name',casename)
        subplot(5, 1, 1);
        pcolor(xx,zg,rho), shading flat, cmocean('dense'); title('$\rho$', 'interpreter', 'latex');
        subplot(5, 1, 2); pcolor(xx,zg,u), shading flat, cmocean('balance'); title('u')
        subplot(5, 1, 3); pcolor(xx,zg,w), shading flat, cmocean('balance'); title('w')
        subplot(5, 1, 4); pcolor(xx,zg,dye1), shading flat, cmocean('matter'); title('dye1')
        subplot(5, 1, 5); pcolor(xx,zg,dye2), shading flat, cmocean('algae'); title('dye2')

    else        % write data to disk
        mkdir(casename), cd(casename)

        %dspins = permute(rho,[2,1]);
        %uspins = permute(u,[2,1]);
        %wspins = permute(w,[2,1]);

        %fid = fopen('rho.orig','wb'); fwrite(fid,dspins,'double'); fclose(fid);
        %fid = fopen('u.orig','wb'); fwrite(fid,uspins,'double'); fclose(fid);
        %fid = fopen('w.orig','wb'); fwrite(fid,wspins,'double'); fclose(fid);

        %% Write params to spins.conf. Change what is written according to your experiment.
        fid = fopen('spins.conf','wt');
        fprintf(fid, '## MODE-1 ISW Shoaling Configuration File \n');
        fprintf(fid, 'name = %s', casename);
        fprintf(fid, '\n# Spatial Parameters \n');
        fprintf(fid,'Lx = %6.2f \n', Lx);
        fprintf(fid,'Ly = %6.2f \n', Ly);
        fprintf(fid,'Lz = %6.2f \n', Lz);
        fprintf(fid,'Nx = %d \n', Nx);
        fprintf(fid,'Ny = %d \n', Ny);
        fprintf(fid,'Nz = %d \n', Nz);

        fprintf(fid,'min_x = %6.2f \n', min_x);
        fprintf(fid,'min_y = %6.2f \n', min_y);
        fprintf(fid,'min_z = %6.2f \n', min_z);

        fprintf(fid, '\n# Expansion types \n');
        fprintf(fid,'type_x = %s \n', type_x);
        fprintf(fid,'type_y = %s \n', type_y);
        fprintf(fid,'type_z = %s \n', type_z);
        fprintf(fid,'mapped_grid = %s \n', mapped_grid);

        fprintf(fid, '\n# Physical Parameters \n');
        fprintf(fid,'g = %12.3f \n', g);
        fprintf(fid,'rot_f = %12.3f \n', rot_f);
        fprintf(fid,'rho_0 = %12.1f \n', rho_0);
        fprintf(fid,'visco = %.2e \n', visco);
        fprintf(fid,'kappa_rho = %.2e \n', kappa_rho);
        fprintf(fid,'kappa_tracer = %.2e \n', kappa_tracer);
        fprintf(fid,'perturb = %.2e \n', pert);

        fprintf(fid, '\n# Problem Parameters \n');
        fprintf(fid,'delta_rho = %4.3f \n', delta_rho);
        fprintf(fid,'pyc_loc = %4.3f \n', pyc_loc);
        fprintf(fid,'h_halfwidth =%4.3f \n',h_halfwidth);
        fprintf(fid,'H1 =%4.3f \n',H1);
        fprintf(fid,'H2 = %4.3f \n', H2);
        fprintf(fid,'L1 = %4.3f \n', L1);
        fprintf(fid, 'L2 = %4.3f \n', L2);
        fprintf(fid,'delta_x = %4.3f \n',delta_x);
        fprintf(fid, 'dye1_loc = %4.3f \n', dye1_loc);
        fprintf(fid, 'dye2_loc = %4.3f \n', dye2_loc);
        fprintf(fid, 'dye1_width = %4.3f \n', dye1_width);
        fprintf(fid, 'dye2_width = %4.3f \n', dye2_width);
        fprintf(fid, 'dye_halfwidth = %4.3f \n', dye_halfwidth);
        fprintf(fid,'enable_tracer= false \n');

        fprintf(fid, '\n# Temporal Parameters \n');
        fprintf(fid,'final_time = %12.8f\n',final_time);
        fprintf(fid,'plot_interval = %12.8f \n',plot_interval);

        fprintf(fid, '\n# Restart Parameters \n');
        fprintf(fid,'restart = false \n');
        fprintf(fid,'restart_time = 0.0 \n');
        fprintf(fid,'restart_sequence=0 \n');
        fprintf(fid,'restart_from_dump = false \n');
        fprintf(fid,'compute_time = -1 \n');

        fprintf(fid, '\n# Filter Parameters \n');
        fprintf(fid,'f_cutoff = %12.8f \n', f_cutoff);
        fprintf(fid,'f_order = %12.8f \n', f_order);
        fprintf(fid,'f_strength = %12.8f \n', f_strength);

        fprintf(fid, '\n# Diagnostics \n');
        if compute_stresses_bottom
            fprintf(fid, 'compute_stresses_bottom = true \n');
        end
        if compute_stresses_top
            fprintf(fid, 'compute_stresses_top = true \n');
        end
        fclose(fid);

        % Copy executable files across to directory
        if isunix
            copyfile([cdir, '/mode1_mode2.x'], '.');
            copyfile([cdir, '/derivatives.x'], '.');
        end

        % And make the derivatives config file
        fid = fopen('spins.conf_deriv','wt');
        fprintf(fid, '## derivative Configuration File \n');
        fprintf(fid, '\n # Spatial Parameters \n');
        fprintf(fid,'Lx = %6.2f \n', Lx);
        fprintf(fid,'Ly = %6.2f \n', Ly);
        fprintf(fid,'Lz = %6.2f \n', Lz);
        fprintf(fid,'Nx = %d \n', Nx);
        fprintf(fid,'Ny = %d \n', Ny);
        fprintf(fid,'Nz = %d \n', Nz);

        fprintf(fid, '\n # Expansion types \n');
        fprintf(fid,'type_x = %s \n', type_x);
        fprintf(fid,'type_y = %s \n', type_y);
        fprintf(fid,'type_z = %s \n', type_z);
        fprintf(fid,'mapped_grid = %s \n', mapped_grid);
        if Ny == 1
            fprintf(fid,'v_exist = false \n');
        else
            warning('derivatives not properly configured');
        end

        fprintf(fid, '\n # Physical Parameters \n');
        fprintf(fid,'rho_0 = %12.1f \n', rho_0);
        fprintf(fid,'visco = %.2e \n', visco);

        fprintf(fid, '\n # Derivative Options \n');
        fprintf(fid,'deriv_files = u \n');
        fprintf(fid,'start_sequence = %d \n', 0);
        fprintf(fid,'final_sequence = %d \n', final_time);
        fprintf(fid,'step_sequence = %d \n', 1);
        fprintf(fid,'deriv_x = false \n');
        fprintf(fid,'deriv_y = false \n');
        fprintf(fid,'deriv_z = false \n');
        fprintf(fid,'do_vor_x = false \n');
        fprintf(fid,'do_vor_y = true \n');
        fprintf(fid,'do_vor_z = false \n');
        fprintf(fid,'do_enstrophy = false \n');
        fprintf(fid,'do_dissipation = false \n');
        fprintf(fid,'do_vort_stretch = false \n');
        fprintf(fid,'do_enst_stretch = false \n');

        fclose(fid);

        cd(cdir);

    end
end

fid = fopen('case_list','wt');
for i = 1:height(par)
    fprintf(fid, char(par.casename(i)));
    fprintf(fid, char('\n'));
end

drawnow;