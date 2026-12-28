module bcb_config_mod
  use iso_fortran_env, only: R8 => real64
  use registry_mod,    only: registry_t, lowercase
  use finer,           only: file_ini
  use global_mod,      only: llen
  use phase_mod,       only: phase_t
  use manifold_groups_mod, only: manifold_group_t
  use ini_values_mod,  only: get_population_reals, get_population_words
  use bc_names_mod
  use config_shared_mod

  implicit none
  private

  integer, parameter         :: max_faces = 6
  integer, parameter, public :: n_variable_file_keys = 20

  ! No Taf-file (the flame temperature of a grain comes from its eq-CEA-file only) and no SFgeo-file (the scale factor
  ! of a grain is SF): neither had a key read by a builder, the file was accepted and changed nothing
  character(len=10), parameter, public :: variable_file_keys(n_variable_file_keys) = [ &
    'ks        ', 'q         ', 'T         ', 'Tref      ', 'hconv     ', &
    'qrad      ', 'eps       ', 'alpha     ', 'beta      ', 'g         ', &
    'krho      ', 'a         ', 'n         ', 'pRef      ', 'rhoGrain  ', &
    'SF        ', 'mach      ', 'p         ', 'phi       ', 'hv0       ' ]

  type, public :: bcb_block_config_t
    logical             :: has_phase = .false.
    character(len=llen) :: phase = ''
    character(len=50)   :: face_names(max_faces) = ''
  end type bcb_block_config_t

  type, public :: bcb_face_patch_t
    character(len=50) :: name = ''
    real(R8)          :: range(4) = 0.0_R8
  end type bcb_face_patch_t

  type, public :: bcb_face_setup_t
    character(len=50) :: name = ''
    character(len=20) :: definition = ''
    logical           :: multipatch = .false.
    logical           :: has_direction = .false.
    character(len=7)  :: direction = ''
    integer           :: patch_count = 0
    type(bcb_face_patch_t), allocatable :: patches(:)
  end type bcb_face_setup_t

  type, public :: bcb_face_runtime_config_t
    character(len=50) :: name = ''
    character(len=20) :: definition = ''
    logical           :: has_direction = .false.
    character(len=7)  :: direction = ''
    logical           :: has_range = .false.
    real(R8)          :: range(4) = 0.0_R8
    logical           :: has_range_file = .false.
    character(len=32) :: range_file = ''
    logical           :: has_inner_patch = .false.
    character(len=50) :: inner_patch = ''
    logical           :: has_outer_patch = .false.
    character(len=50) :: outer_patch = ''
  end type bcb_face_runtime_config_t

  type, public :: bcb_periodic_config_t
    integer :: blocks(2) = 0
    integer :: faces(2) = 0
    logical :: has_connection = .false.
  end type bcb_periodic_config_t

  type, public :: bcb_connection_config_t
    real(R8) :: ks = 0.0_R8
    logical  :: has_ks = .false.
  end type bcb_connection_config_t

  type, public :: bcb_wall_fluid_config_t
    real(R8) :: q = 0.0_R8
    real(R8) :: T = 0.0_R8
    real(R8) :: ks = 0.0_R8
    real(R8) :: qrad = 0.0_R8
    real(R8) :: eps = 0.0_R8
    logical  :: has_q = .false.
    logical  :: has_T = .false.
    logical  :: has_ks = .false.
    logical  :: has_qrad = .false.
    logical  :: has_eps = .false.
  end type bcb_wall_fluid_config_t

  type, public :: bcb_gsi_fluid_config_t
    real(R8) :: T = 0.0_R8
    real(R8) :: qrad = 0.0_R8
    real(R8) :: eps = 0.0_R8
    real(R8) :: cp = 0.0_R8
    real(R8) :: Ti = 0.0_R8
    real(R8) :: dh = 0.0_R8
    logical  :: has_T = .false.
    logical  :: has_ks = .false.
    logical  :: has_qrad = .false.
    logical  :: has_eps = .false.
    logical  :: has_cp = .false.
    logical  :: has_Ti = .false.
    logical  :: has_dh = .false.
    character(len=32) :: surface_reactions_model = 'none'
    character(len=32) :: pyrolysis_model = 'none'
    ! BC 506, the pyrolysing ablator: pyrolysis_gas names the table of a [GPB-Pyrolysis<n>] (GPB writes it into
    ! <phase>-pyrolysis.dat), phi = mdot_pg/mdot_ch = rho_v/rho_ch - 1, hv0 the virgin-material enthalpy [J/kg]
    character(len=64) :: pyrolysis_gas = ''
    real(R8) :: phi = 0.0_R8
    real(R8) :: hv0 = 0.0_R8
    logical  :: has_pyrolysis_gas = .false.
    logical  :: has_phi = .false.
    logical  :: has_hv0 = .false.
    ! BC 504, the pyrolysing fuel: the binder volume fraction of a fuel loaded with a condensed phase, in (0, 1]; 1,
    ! the default, an unloaded fuel. The solver takes the pyrolysis law times it (the last field of the record)
    real(R8) :: binder_vf = 1.0_R8
    logical  :: has_binder_vf = .false.
    ! solid rocket propellant properties (APN law)
    real(R8) :: a = 0.0_R8
    real(R8) :: n = 0.0_R8
    real(R8) :: pRef = 1.0_R8
    real(R8) :: rhoGrain = 0.0_R8
    real(R8) :: SF = 1.0_R8
    logical  :: has_a = .false.
    ! how the solver applies the grain (the mode of the 502 record): grain-wall = T, a wall that blows the gas in (mode 1);
    ! F, the default, an inlet (mode 2)
    logical  :: grain_wall = .false.
    type(config_turbulence_t) :: turbulence
  end type bcb_gsi_fluid_config_t

  type, public :: bcb_wall_solid_config_t
    real(R8) :: q = 0.0_R8
    real(R8) :: T = 0.0_R8
    character(len=32) :: q_timefile = 'none'
    character(len=32) :: T_timefile = 'none'
    real(R8) :: qrad = 0.0_R8
    real(R8) :: hconv = 0.0_R8
    real(R8) :: Tref = 0.0_R8
    real(R8) :: eps = 0.0_R8
    logical  :: has_q = .false.
    logical  :: has_T = .false.
    logical  :: has_q_timefile = .false.
    logical  :: has_T_timefile = .false.
    logical  :: has_qrad = .false.
    logical  :: has_hconv = .false.
    logical  :: has_Tref = .false.
    logical  :: has_eps = .false.
  end type bcb_wall_solid_config_t

  !> FUSS ablating wall of a solid phase: ablating = T on a wall writes BC 306 (lambda, Tinf, bprime-file,
  !> env-file); on a connection it writes BC 307 where the connection pass makes the face the FUSS side of a
  !> FUSS-MOSE 103 interface (the 103 integers, then Tinf, bprime-file). The file names are written bare, like
  !> the time files of 301 and 302, and keep 32 characters (get_file_name32).
  type, public :: bcb_ablating_config_t
    logical  :: ablating = .false.
    real(R8) :: lambda = 0.0_R8
    real(R8) :: Tinf = 0.0_R8
    character(len=32) :: bprime_file = 'none'
    character(len=32) :: env_file = 'none'
    logical  :: has_ablating = .false.
    logical  :: has_lambda = .false.
    logical  :: has_Tinf = .false.
    logical  :: has_bprime_file = .false.
    logical  :: has_env_file = .false.
  end type bcb_ablating_config_t

  type, public :: bcb_ig_boundary_config_t
    real(R8) :: p0 = 0.0_R8
    real(R8) :: T0 = 0.0_R8
    real(R8) :: h0 = 0.0_R8
    real(R8) :: mach = 0.0_R8
    real(R8) :: T = 0.0_R8
    real(R8) :: g = 0.0_R8
    real(R8) :: p = 0.0_R8
    real(R8) :: rel_fac = 1.0_R8
    real(R8) :: Ae_At = 0.0_R8
    real(R8) :: psup = 0.0_R8
    real(R8) :: psub = 0.0_R8
    real(R8) :: a1_a3 = 0.0_R8
    character(len=32) :: p0_time_file = 'none'
    character(len=32) :: p_time_file = 'none'
    character(len=32) :: time_file = 'none'
    logical           :: periodic = .false.
    type(config_velocity_t)   :: velocity
    type(config_turbulence_t) :: turbulence
  end type bcb_ig_boundary_config_t

  type, public :: bcb_dp_material_config_t
    integer :: npcp = 0
    logical :: has_gp = .false.
    logical :: kV_given = .false.        ! kV given in the section: delta > 0 overrides it (build_inflow_outflow_dp)
    real(R8), allocatable :: krho(:)
    real(R8), allocatable :: kV(:)
    real(R8), allocatable :: delta(:)    ! acceleration length [m] (deck: cm); > 0 everywhere: 411/413, field 2
    real(R8), allocatable :: kT(:)
    real(R8), allocatable :: gp(:)
    real(R8), allocatable :: up(:)
    real(R8), allocatable :: vp(:)
    real(R8), allocatable :: wp(:)
    real(R8), allocatable :: velocity_magnitude(:)
    real(R8), allocatable :: Tp(:)
    real(R8), allocatable :: rp(:)
    real(R8), allocatable :: sigmap(:)
    real(R8), allocatable :: ds(:)
    real(R8), allocatable :: alphap(:)
    real(R8), allocatable :: betap(:)
    real(R8), allocatable :: rRes(:)
    real(R8), allocatable :: Tsat(:)
    character(len=llen), allocatable :: distribution(:)
  end type bcb_dp_material_config_t

  type, public :: bcb_dp_boundary_config_t
    type(bcb_dp_material_config_t), allocatable :: materials(:)
  end type bcb_dp_boundary_config_t

  type, public :: bcb_unwrapped_config_t
    character(len=128) :: linefile = ''
    real(R8)           :: center(3) = 0.0_R8
    integer            :: strip_j_face = 1
    integer            :: face = 0
    character(len=8)   :: axis = ''      ! '' = from the face geometry, else x|y|z
    integer            :: n_repeat = 1   ! sector strips: the strip covers 2 pi / n_repeat of the face
    logical            :: has_linefile = .false.
    logical            :: has_center = .false.
  end type bcb_unwrapped_config_t

  public :: load_bcb_block_config
  public :: load_bcb_face_setup
  public :: load_bcb_face_runtime_config
  public :: load_bcb_periodic_config
  public :: load_bcb_manifold_config
  public :: load_bcb_connection_config
  public :: load_bcb_wall_fluid_config
  public :: load_bcb_wall_solid_config
  public :: load_bcb_ablating_config
  public :: load_bcb_ig_boundary_config
  public :: load_bcb_gsi_fluid_config
  public :: load_bcb_dp_boundary_config
  public :: gsi_variant
  public :: check_gsi_keys
  public :: dp_inlet_key_given
  public :: load_bcb_unwrapped_config
  public :: write_bcb_registry_markdown

contains

  subroutine load_bcb_block_config(sini, section_name, nfaces, cfg)
    use input_keys_mod, only: input_keys_check_section
    implicit none
    type(file_ini), intent(inout)         :: sini
    character(*), intent(in)              :: section_name
    integer, intent(in)                   :: nfaces
    type(bcb_block_config_t), intent(out) :: cfg

    character(len=4) :: ind
    integer :: error, ff

    call input_keys_check_section(sini, section_name, 'block')
    cfg%has_phase = .false.
    cfg%phase = ''
    cfg%face_names = ''

    call sini%get(section_name=section_name, option_name='phase', val=cfg%phase, error=error)
    cfg%has_phase = error == 0

    do ff = 1, min(nfaces, max_faces)
      write(ind, '(I4)') ff
      call sini%get(section_name=section_name, option_name='face'//trim(adjustl(ind)), &
                    val=cfg%face_names(ff), error=error)
      if (error /= 0) cfg%face_names(ff) = ''
    enddo
  end subroutine load_bcb_block_config

  !> full-plate and z-hydra are read by the injector-plate mapping only (read_plate_config,
  !> builder_plate.f90), that is in a section with range-file. Anywhere else the key would
  !> be ignored: ERROR under strict-keys, WARNING otherwise, once per section.
  subroutine check_plate_keys(sini, section, has_range_file)
    use input_keys_mod, only: input_keys_refuse_or_warn
    implicit none
    type(file_ini), intent(inout) :: sini
    character(*), intent(in)     :: section
    logical, intent(in)          :: has_range_file
    character(len=:), allocatable :: option_pairs(:), key
    character(len=llen), allocatable, save :: done(:)
    integer :: i

    if (has_range_file) return
    if (.not. allocated(done)) allocate(done(0))
    do i = 1, size(done)
      if (trim(done(i)) == section) return
    enddo
    done = [character(len=llen) :: done, section]
    do while (sini%loop(section_name=section, option_pairs=option_pairs))
      key = trim(option_pairs(1))
      if (key /= 'full-plate' .and. key /= 'z-hydra') cycle
      call input_keys_refuse_or_warn('key '//key//' of section ['//section//']: not honoured (read only with'// &
                                     ' range-file, by the injector-plate mapping)')
    enddo
  end subroutine check_plate_keys

  !> `<phase>-type` is read in one place only (types_bc.f90, dispersed_axis_override):
  !> a dispersed phase on a face of type axisymmetric. Anywhere else the key would be
  !> ignored: ERROR under strict-keys, WARNING otherwise, once per section. `label` is
  !> the section name of the deck (`section` may be the copy the builders read).
  subroutine check_phase_type_keys(sini, section, label, definition)
    use input_keys_mod, only: input_keys_phase_key, input_keys_refuse_or_warn
    implicit none
    type(file_ini), intent(inout) :: sini
    character(*), intent(in)     :: section, label, definition
    character(len=:), allocatable :: option_pairs(:), key, why
    character(len=llen) :: pname, ptype
    character(len=llen), allocatable, save :: done(:)
    integer :: i

    if (.not. allocated(done)) allocate(done(0))
    do i = 1, size(done)
      if (trim(done(i)) == label) return
    enddo
    done = [character(len=llen) :: done, label]
    do while (sini%loop(section_name=section, option_pairs=option_pairs))
      key = trim(option_pairs(1))
      if (.not. input_keys_phase_key(key, 'type', pname, ptype)) cycle
      if (trim(ptype) == 'DP' .and. trim(adjustl(definition)) == trim(MARKER_AXIS)) cycle
      if (trim(ptype) /= 'DP') then
        why = trim(pname)//' is not a dispersed phase'
      elseif (len_trim(definition) == 0) then
        why = 'the section has no type'
      else
        why = 'type = '//trim(adjustl(definition))
      endif
      call input_keys_refuse_or_warn('key '//key//' of section ['//label//']: not honoured ('//why// &
                                     '): only a dispersed phase on a face of type axisymmetric reads it')
    enddo
  end subroutine check_phase_type_keys

  subroutine load_bcb_face_setup(sini, bc_name, cfg)
    use input_keys_mod, only: input_keys_check_section
    implicit none
    type(file_ini), intent(inout)        :: sini
    character(*), intent(in)             :: bc_name
    type(bcb_face_setup_t), intent(out)  :: cfg

    character(len=:), allocatable :: option_pairs(:)
    character(len=4) :: ind
    integer :: error, patch_error, patch_count, p
    logical :: has_range_file, has_inner_patch, has_outer_patch

    cfg%name = bc_name
    cfg%definition = ''
    cfg%multipatch = .false.
    cfg%has_direction = .false.
    cfg%direction = ''
    cfg%patch_count = 0
    has_range_file = .false.
    has_inner_patch = .false.
    has_outer_patch = .false.
    if (allocated(cfg%patches)) deallocate(cfg%patches)

    call input_keys_check_section(sini, trim(bc_name), 'section')
    do while (sini%loop(section_name=trim(bc_name), option_pairs=option_pairs))
      if (index(option_pairs(1), 'patch') == 1) cfg%multipatch = .true.
      if (trim(option_pairs(1)) == 'range-file') has_range_file = .true.
      if (trim(option_pairs(1)) == 'inner-patch') has_inner_patch = .true.
      if (trim(option_pairs(1)) == 'outer-patch') has_outer_patch = .true.
    enddo

    call sini%get(section_name=trim(bc_name), option_name='type', val=cfg%definition, error=error)
    if (error == 0) then
      call check_assignment_with_input(trim(cfg%definition), cfg%definition)
    elseif (.not. cfg%multipatch .and. .not. (has_range_file .and. &
      has_inner_patch .and. has_outer_patch)) then
      call check_assignment_no_input(trim(cfg%name), cfg%definition)
    endif
    call check_phase_type_keys(sini, trim(bc_name), trim(bc_name), cfg%definition)
    call check_plate_keys(sini, trim(bc_name), has_range_file)

    call sini%get(section_name=trim(bc_name), option_name='direction', val=cfg%direction, error=error)
    cfg%has_direction = error == 0
    if (cfg%has_direction) then
      if (verify(trim(adjustl(cfg%direction)), 'xyzrtijk') /= 0 .or. len_trim(cfg%direction) == 0) then
        write(*,'(A)') '[ERROR] key direction of section ['//trim(bc_name)//']: value '//trim(cfg%direction)// &
          ' is not a direction (letters x, y, z, r, t, i, j, k, lower case)'
        stop 1
      endif
    endif

    if (.not. cfg%multipatch) return
    if (.not. cfg%has_direction) return

    patch_count = 0
    do
      patch_count = patch_count + 1
      write(ind, '(I4)') patch_count
      call sini%get(section_name=trim(bc_name), option_name='patch'//trim(adjustl(ind)), val=cfg%name, error=patch_error)
      if (patch_error /= 0) exit
    enddo

    cfg%patch_count = patch_count - 1
    if (cfg%patch_count <= 0) return

    allocate(cfg%patches(1:cfg%patch_count))
    do p = 1, cfg%patch_count
      write(ind, '(I4)') p
      call sini%get(section_name=trim(bc_name), option_name='patch'//trim(adjustl(ind)), val=cfg%patches(p)%name, error=error)
      call sini%get(section_name=trim(bc_name), option_name='range'//trim(adjustl(ind)), val=cfg%patches(p)%range, error=error)
      if (error /= 0) cfg%patches(p)%range = 0.0_R8
    enddo

    cfg%name = bc_name
  end subroutine load_bcb_face_setup

  subroutine load_bcb_periodic_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)               :: sourceini
    character(*), intent(in)                 :: section
    type(bcb_periodic_config_t), intent(out) :: cfg

    integer :: error

    cfg%blocks = 0
    cfg%faces = 0
    cfg%has_connection = .false.

    call sourceini%get(section_name=section, option_name='blocks', val=cfg%blocks, error=error)
    call sourceini%get(section_name=section, option_name='faces', val=cfg%faces, error=error)
    cfg%has_connection = (error == 0)
  end subroutine load_bcb_periodic_config

  !> A file name written into the BC record (time-file, p0-time-file, q-time-file, T-time-file; the
  !> p-time-file name, which no record carries, is checked the same way): ATLAS keeps 32 characters of
  !> it (the record field; FUSS reads the wall series name with 32 characters too, MOSE the 402 series
  !> name as written, up to 256). A longer name of a file the user provides
  !> would be truncated in the record and the solver would look for a file that does not exist:
  !> refused. The time-file of a section with line-file is written by ATLAS itself under the same
  !> 32 characters (file and record agree, as upstream): accepted, with one LOG line per name.
  subroutine get_file_name32(sourceini, section, key, val, error)
    implicit none
    type(file_ini), intent(in)     :: sourceini
    character(len=*), intent(in)   :: section, key
    character(len=32), intent(out) :: val
    integer, intent(out)           :: error
    character(len=llen)            :: buffer, linefile
    character(len=llen), allocatable, save :: announced(:)
    integer                        :: lerr, i

    buffer = ''
    call sourceini%get(section_name=section, option_name=key, val=buffer, error=error)
    if (error /= 0) then
      val = 'none'
      return
    endif
    val = buffer(1:32)
    if (len_trim(buffer) <= 32) return
    linefile = ''
    lerr = 1
    if (key == 'time-file') call sourceini%get(section_name=section, option_name='line-file', val=linefile, error=lerr)
    if (lerr /= 0) then
      write(*,'(A)') '[ERROR] key '//key//': file name longer than 32 characters: the BC record keeps 32'// &
                     ' characters of it, so the solver would look for a file that does not exist'// &
                     ' (shorten the name): '//trim(buffer)
      stop 1
    endif
    if (.not. allocated(announced)) allocate(announced(0))
    do i = 1, size(announced)
      if (trim(announced(i)) == trim(buffer)) return
    enddo
    announced = [character(len=llen) :: announced, buffer]
    write(*,'(A)') ' [LOG] time-file '//trim(buffer)//' (written from line-file '//trim(linefile)// &
                   ') is named '//trim(val)//': the BC record keeps 32 characters'
  end subroutine get_file_name32

  subroutine load_bcb_face_runtime_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(inout)            :: sourceini
    character(*), intent(in)                 :: section
    type(bcb_face_runtime_config_t), intent(out) :: cfg

    integer :: error
    logical :: file_named_multipatch

    cfg%name = ''
    cfg%definition = ''
    cfg%has_direction = .false.
    cfg%direction = ''
    cfg%has_range = .false.
    cfg%range = 0.0_R8
    cfg%has_range_file = .false.
    cfg%range_file = ''
    cfg%has_inner_patch = .false.
    cfg%inner_patch = ''
    cfg%has_outer_patch = .false.
    cfg%outer_patch = ''

    call sourceini%get(section_name=section, option_name='name', val=cfg%name, &
      error=error)

    call sourceini%get(section_name=section, option_name='direction', &
      val=cfg%direction, error=error)
    cfg%has_direction = (error == 0)

    call sourceini%get(section_name=section, option_name='range', val=cfg%range, &
      error=error)
    cfg%has_range = (error == 0)

    call sourceini%get(section_name=section, option_name='range-file', &
      val=cfg%range_file, error=error)
    cfg%has_range_file = (error == 0)

    call sourceini%get(section_name=section, option_name='inner-patch', &
      val=cfg%inner_patch, error=error)
    cfg%has_inner_patch = (error == 0)

    call sourceini%get(section_name=section, option_name='outer-patch', &
      val=cfg%outer_patch, error=error)
    cfg%has_outer_patch = (error == 0)

    file_named_multipatch = cfg%has_range_file .and. cfg%has_inner_patch .and. &
      cfg%has_outer_patch

    call sourceini%get(section_name=section, option_name='type', &
      val=cfg%definition, error=error)
    if (error == 0) then
      call check_assignment_with_input(trim(cfg%definition), cfg%definition)
    elseif (.not. file_named_multipatch) then
      call check_assignment_no_input(trim(cfg%name), cfg%definition)
    endif
    ! the sections of a multipatch face (the face-level section is checked by load_bcb_face_setup)
    if (len_trim(cfg%name) > 0) call check_phase_type_keys(sourceini, section, trim(cfg%name), cfg%definition)

  end subroutine load_bcb_face_runtime_config

  !> A manifold section (BC 501): the faces it joins by role, `outlet = b:f, ...` and `inlet = b:f, ...` (the deck's
  !> block numbers, faces 1-6, the pairs apart by commas or blanks; both lists required), and the parameters of the
  !> group, K, rf, mdot-ratio, p0-ratio, dh0 (defaults 0, 1, 1, 1, 0 J/kg). Refused, naming the section and the key:
  !> a missing or empty list, a pair not of the form block:face, a block below 1, a face outside 1-6, a face in both
  !> lists, K < 0, rf outside (0, 1], a ratio not above 0.
  subroutine load_bcb_manifold_config(sourceini, section, name, g)
    implicit none
    type(file_ini),         intent(in)  :: sourceini
    character(*),           intent(in)  :: section, name
    type(manifold_group_t), intent(out) :: g

    integer :: i, j

    g%name = name
    call get_pairs('outlet', g%out_bf, g%n_out)
    call get_pairs('inlet',  g%in_bf,  g%n_in)
    do i = 1, g%n_out
      do j = 1, g%n_in
        if (all(g%out_bf(:,i) == g%in_bf(:,j))) then
          write(*,'(A,I0,A,I0,A)') '[ERROR] ['//trim(name)//'] (manifold): face ', g%out_bf(2,i), ' of block ', &
            g%out_bf(1,i), ' is in both the outlet and the inlet list: a face has one role'
          stop 1
        endif
      enddo
    enddo

    call get_real('K',          g%K,          0.0_R8)
    call get_real('rf',         g%rf,         1.0_R8)
    call get_real('mdot-ratio', g%mdot_ratio, 1.0_R8)
    call get_real('p0-ratio',   g%p0_ratio,   1.0_R8)
    call get_real('dh0',        g%dh0,        0.0_R8)
    if (g%K < 0.0_R8) call refuse('K', 'must be 0 or positive: the loss on the dynamic head of the outlet faces')
    if (g%rf <= 0.0_R8 .or. g%rf > 1.0_R8) call refuse('rf', 'must be in (0, 1]')
    if (g%mdot_ratio <= 0.0_R8) call refuse('mdot-ratio', 'must be positive: the mass flow in over the mass flow out')
    if (g%p0_ratio <= 0.0_R8) call refuse('p0-ratio', 'must be positive: the total pressure in over the total pressure out')

  contains

    subroutine get_real(key, val, default)
      character(*), intent(in)  :: key
      real(R8),     intent(out) :: val
      real(R8),     intent(in)  :: default
      integer :: error
      val = default
      call sourceini%get(section_name=section, option_name=key, val=val, error=error)
      if (error /= 0) val = default
    end subroutine get_real

    subroutine refuse(key, why)
      character(*), intent(in) :: key, why
      write(*,'(A)') '[ERROR] ['//trim(name)//'] (manifold): '//key//' '//why
      stop 1
    end subroutine refuse

    !> The block:face pairs of the list `key`
    subroutine get_pairs(key, bf, n)
      character(*),         intent(in)  :: key
      integer, allocatable, intent(out) :: bf(:,:)
      integer,              intent(out) :: n
      integer, parameter :: NMAX = 64
      character(len=1024) :: txt
      character(len=64)   :: tok
      integer :: error, p, c, ios, b, f, pairs(2,NMAX)

      txt = ''
      call sourceini%get(section_name=section, option_name=key, val=txt, error=error)
      if (error /= 0) txt = ''
      do p = 1, len_trim(txt)
        if (txt(p:p) == ',') txt(p:p) = ' '
      enddo
      if (len_trim(txt) == 0) then
        if (key == 'outlet') then
          call refuse(key, 'is required: the faces where the gas leaves the domain, as block:face pairs (outlet = 1:2)')
        else
          call refuse(key, 'is required: the faces where the gas comes back in, as block:face pairs (inlet = 4:2)')
        endif
      endif

      n = 0
      txt = adjustl(txt)
      do while (len_trim(txt) > 0)
        p = index(txt, ' ')
        tok = txt(1:p-1)
        txt = adjustl(txt(p:))
        c = index(tok, ':')
        ios = 1
        if (c > 1 .and. c < len_trim(tok)) then
          read(tok(1:c-1), *, iostat=ios) b
          if (ios == 0) read(tok(c+1:), *, iostat=ios) f
        endif
        if (ios /= 0) call refuse(key, 'has the pair "'//trim(tok)//'", which is not block:face (two integers)')
        if (b < 1) call refuse(key, 'has the pair "'//trim(tok)//'": the block number starts at 1')
        if (f < 1 .or. f > 6) call refuse(key, 'has the pair "'//trim(tok)//'": the face is 1 to 6')
        if (n == NMAX) call refuse(key, 'lists more than 64 faces')
        n = n + 1
        pairs(:,n) = [b, f]
      enddo
      allocate(bf(2,n))
      bf = pairs(:,1:n)
    end subroutine get_pairs

  end subroutine load_bcb_manifold_config

  subroutine load_bcb_connection_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)                 :: sourceini
    character(*), intent(in)                   :: section
    type(bcb_connection_config_t), intent(out) :: cfg

    integer :: error

    ! Optional: a connection or a chimera without ks is a smooth interface
    call sourceini%get(section_name=section, option_name='ks', val=cfg%ks, error=error)
    cfg%has_ks = error == 0
    if (.not. cfg%has_ks) cfg%ks = 0.0_R8
  end subroutine load_bcb_connection_config

  subroutine load_bcb_wall_fluid_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)                 :: sourceini
    character(*), intent(in)                   :: section
    type(bcb_wall_fluid_config_t), intent(out) :: cfg

    integer :: error

    call sourceini%get(section_name=section, option_name='q', val=cfg%q, error=error)
    cfg%has_q = error == 0
    if (.not. cfg%has_q) cfg%q = 0.0_R8

    call sourceini%get(section_name=section, option_name='T', val=cfg%T, error=error)
    cfg%has_T = error == 0
    if (.not. cfg%has_T) cfg%T = 0.0_R8

    call sourceini%get(section_name=section, option_name='ks', val=cfg%ks, error=error)
    cfg%has_ks = error == 0
    if (.not. cfg%has_ks) cfg%ks = 0.0_R8

    call sourceini%get(section_name=section, option_name='qrad', val=cfg%qrad, error=error)
    cfg%has_qrad = error == 0
    if (.not. cfg%has_qrad) cfg%qrad = 0.0_R8

    call sourceini%get(section_name=section, option_name='eps', val=cfg%eps, error=error)
    cfg%has_eps = error == 0
    if (.not. cfg%has_eps) cfg%eps = 0.0_R8
  end subroutine load_bcb_wall_fluid_config

  subroutine load_bcb_wall_solid_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)                 :: sourceini
    character(*), intent(in)                   :: section
    type(bcb_wall_solid_config_t), intent(out) :: cfg

    integer :: error

    call get_file_name32(sourceini, section, 'q-time-file', cfg%q_timefile, error)
    cfg%has_q_timefile = error == 0
    if (.not. cfg%has_q_timefile) cfg%q_timefile = 'none'

    call get_file_name32(sourceini, section, 'T-time-file', cfg%T_timefile, error)
    cfg%has_T_timefile = error == 0
    if (.not. cfg%has_T_timefile) cfg%T_timefile = 'none'

    call sourceini%get(section_name=section, option_name='q', val=cfg%q, error=error)
    cfg%has_q = error == 0
    if (.not. cfg%has_q) cfg%q = 0.0_R8

    call sourceini%get(section_name=section, option_name='T', val=cfg%T, error=error)
    cfg%has_T = error == 0
    if (.not. cfg%has_T) cfg%T = 0.0_R8

    call sourceini%get(section_name=section, option_name='qrad', val=cfg%qrad, error=error)
    cfg%has_qrad = error == 0
    if (.not. cfg%has_qrad) cfg%qrad = 0.0_R8

    call sourceini%get(section_name=section, option_name='hconv', val=cfg%hconv, error=error)
    cfg%has_hconv = error == 0
    if (.not. cfg%has_hconv) cfg%hconv = 0.0_R8

    call sourceini%get(section_name=section, option_name='Tref', val=cfg%Tref, error=error)
    cfg%has_Tref = error == 0
    if (.not. cfg%has_Tref) cfg%Tref = 0.0_R8

    call sourceini%get(section_name=section, option_name='eps', val=cfg%eps, error=error)
    cfg%has_eps = error == 0
    if (.not. cfg%has_eps) cfg%eps = 0.0_R8
  end subroutine load_bcb_wall_solid_config

  subroutine load_bcb_ablating_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)               :: sourceini
    character(*), intent(in)                 :: section
    type(bcb_ablating_config_t), intent(out) :: cfg

    integer :: error

    call sourceini%get(section_name=section, option_name='ablating', val=cfg%ablating, error=error)
    cfg%has_ablating = error == 0
    if (.not. cfg%has_ablating) cfg%ablating = .false.

    call sourceini%get(section_name=section, option_name='lambda', val=cfg%lambda, error=error)
    cfg%has_lambda = error == 0
    if (.not. cfg%has_lambda) cfg%lambda = 0.0_R8

    call sourceini%get(section_name=section, option_name='Tinf', val=cfg%Tinf, error=error)
    cfg%has_Tinf = error == 0
    if (.not. cfg%has_Tinf) cfg%Tinf = 0.0_R8

    call get_file_name32(sourceini, section, 'bprime-file', cfg%bprime_file, error)
    cfg%has_bprime_file = error == 0

    call get_file_name32(sourceini, section, 'env-file', cfg%env_file, error)
    cfg%has_env_file = error == 0
  end subroutine load_bcb_ablating_config

  subroutine load_bcb_ig_boundary_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)                  :: sourceini
    character(*), intent(in)                    :: section
    type(bcb_ig_boundary_config_t), intent(out) :: cfg

    integer :: error

    call sourceini%get(section_name=section, option_name='mach', val=cfg%mach, error=error)
    if (error /= 0) cfg%mach = 0.0_R8
    call sourceini%get(section_name=section, option_name='p0', val=cfg%p0, error=error)
    if (error /= 0) cfg%p0 = 0.0_R8
    call sourceini%get(section_name=section, option_name='T0', val=cfg%T0, error=error)
    if (error /= 0) cfg%T0 = 0.0_R8
    call sourceini%get(section_name=section, option_name='h0', val=cfg%h0, error=error)
    if (error /= 0) cfg%h0 = 0.0_R8
    call sourceini%get(section_name=section, option_name='T', val=cfg%T, error=error)
    if (error /= 0) cfg%T = 0.0_R8
    call sourceini%get(section_name=section, option_name='g', val=cfg%g, error=error)
    if (error /= 0) cfg%g = 0.0_R8
    ! 'rt' was the name of the nozzle mass flux until June 2026 (ATLAS 7bae255 renamed it 'g'): a deck
    ! that still uses it gets the unknown-key diagnostic of input_keys_mod, whose hint names 'g'.
    call sourceini%get(section_name=section, option_name='p', val=cfg%p, error=error)
    if (error /= 0) cfg%p = 0.0_R8

    call get_file_name32(sourceini, section, 'p0-time-file', cfg%p0_time_file, error)
    if (error /= 0) cfg%p0_time_file = 'none'
    call get_file_name32(sourceini, section, 'p-time-file', cfg%p_time_file, error)
    if (error /= 0) cfg%p_time_file = 'none'
    call get_file_name32(sourceini, section, 'time-file', cfg%time_file, error)
    if (error /= 0) cfg%time_file = 'none'
    call sourceini%get(section_name=section, option_name='periodic', val=cfg%periodic, error=error)
    if (error /= 0) cfg%periodic = .false.

    call sourceini%get(section_name=section, option_name='rf', val=cfg%rel_fac, error=error)
    if (error /= 0) cfg%rel_fac = 1.0_R8

    call sourceini%get(section_name=section, option_name='Ae_At', val=cfg%Ae_At, error=error)
    if (error /= 0) cfg%Ae_At = 0.0_R8
    call sourceini%get(section_name=section, option_name='psub', val=cfg%psub, error=error)
    if (error /= 0) cfg%psub = 0.0_R8
    call sourceini%get(section_name=section, option_name='psup', val=cfg%psup, error=error)
    if (error /= 0) cfg%psup = 0.0_R8
    call sourceini%get(section_name=section, option_name='a1-a3', val=cfg%a1_a3, error=error)
    if (error /= 0) cfg%a1_a3 = 0.0_R8

    call load_shared_velocity_config(sourceini, cfg%velocity, section)
    call load_shared_turbulence_config(sourceini, cfg%turbulence, section, boundary=.true.)
  end subroutine load_bcb_ig_boundary_config

  subroutine load_bcb_gsi_fluid_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)                :: sourceini
    character(*), intent(in)                  :: section
    type(bcb_gsi_fluid_config_t), intent(out) :: cfg

    integer :: error

    call load_shared_turbulence_config(sourceini, cfg%turbulence, section, boundary=.true.)

    call sourceini%get(section_name=section, option_name='a', val=cfg%a, error=error)
    cfg%has_a = error == 0
    if (error /= 0) cfg%a = 0.0_R8
    call sourceini%get(section_name=section, option_name='n', val=cfg%n, error=error)
    if (error /= 0) cfg%n = 0.0_R8
    call sourceini%get(section_name=section, option_name='pRef', val=cfg%pRef, error=error)
    if (error /= 0) cfg%pRef = 1.0_R8
    call sourceini%get(section_name=section, option_name='rhoGrain', val=cfg%rhoGrain, error=error)
    if (error /= 0) cfg%rhoGrain = 0.0_R8
    call sourceini%get(section_name=section, option_name='SF', val=cfg%SF, error=error)
    if (error /= 0) cfg%SF = 1.0_R8
    ! grain-wall: T the grain is a wall that blows the products in (mode 1); F, the default, an inlet (mode 2)
    call sourceini%get(section_name=section, option_name='grain-wall', val=cfg%grain_wall, error=error)
    if (error /= 0) cfg%grain_wall = .false.

    call sourceini%get(section_name=section, option_name='T', val=cfg%T, error=error)
    cfg%has_T = error == 0
    if (.not. cfg%has_T) cfg%T = 0.0_R8

    call sourceini%get(section_name=section, option_name='qrad', val=cfg%qrad, error=error)
    cfg%has_qrad = error == 0
    if (.not. cfg%has_qrad) cfg%qrad = 0.0_R8

    call sourceini%get(section_name=section, option_name='eps', val=cfg%eps, error=error)
    cfg%has_eps = error == 0
    if (.not. cfg%has_eps) cfg%eps = 0.0_R8

    call sourceini%get(section_name=section, option_name='surface-reactions', val=cfg%surface_reactions_model, error=error)
    if (error /= 0) cfg%surface_reactions_model = 'none'

    call sourceini%get(section_name=section, option_name='pyrolysis-model', val=cfg%pyrolysis_model, error=error)
    if (error /= 0) cfg%pyrolysis_model = 'none'

    call sourceini%get(section_name=section, option_name='pyrolysis-gas', val=cfg%pyrolysis_gas, error=error)
    cfg%has_pyrolysis_gas = error == 0 .and. len_trim(cfg%pyrolysis_gas) > 0
    if (.not. cfg%has_pyrolysis_gas) cfg%pyrolysis_gas = ''

    call sourceini%get(section_name=section, option_name='phi', val=cfg%phi, error=error)
    cfg%has_phi = error == 0
    if (.not. cfg%has_phi) cfg%phi = 0.0_R8

    call sourceini%get(section_name=section, option_name='hv0', val=cfg%hv0, error=error)
    cfg%has_hv0 = error == 0
    if (.not. cfg%has_hv0) cfg%hv0 = 0.0_R8

    call sourceini%get(section_name=section, option_name='binder-volume-fraction', val=cfg%binder_vf, error=error)
    cfg%has_binder_vf = error == 0
    if (.not. cfg%has_binder_vf) cfg%binder_vf = 1.0_R8

    call sourceini%get(section_name=section, option_name='cp', val=cfg%cp, error=error)
    cfg%has_cp = error == 0
    if (.not. cfg%has_cp) cfg%cp = 0.0_R8

    call sourceini%get(section_name=section, option_name='Ti', val=cfg%Ti, error=error)
    cfg%has_Ti = error == 0
    if (.not. cfg%has_Ti) cfg%Ti = 0.0_R8

    call sourceini%get(section_name=section, option_name='dh', val=cfg%dh, error=error)
    cfg%has_dh = error == 0
    if (.not. cfg%has_dh) cfg%dh = 0.0_R8

  end subroutine load_bcb_gsi_fluid_config

  !> The gsi variant the keys of a section select, tested in this order: 503 melting (cp, dh, T and qrad),
  !> 504 pyrolysis (pyrolysis-model and qrad, no surface-reactions), 505 surface reactions (surface-reactions
  !> and qrad, no pyrolysis-model, no pyrolysis-gas), 506 pyrolysing ablator (surface-reactions, pyrolysis-gas
  !> and qrad, no pyrolysis-model), else 502, the solid-propellant grain. One rule for the record of a fluid phase
  !> and for a dispersed phase on the face. phi and hv0 do not select: a cell that a phi-file does not reach stays a
  !> 506 (and stops the builder). pyrolysis-model with surface-reactions is refused before (check_gsi_keys).
  pure integer function gsi_variant(cfg) result(id)
    implicit none
    type(bcb_gsi_fluid_config_t), intent(in) :: cfg

    if (cfg%has_cp .and. cfg%has_dh .and. cfg%has_T .and. cfg%has_qrad) then
      id = 503
    elseif (cfg%pyrolysis_model /= 'none' .and. cfg%has_qrad .and. cfg%surface_reactions_model == 'none') then
      id = 504
    elseif (cfg%surface_reactions_model /= 'none' .and. cfg%has_qrad .and. cfg%pyrolysis_model == 'none' .and. &
            .not. cfg%has_pyrolysis_gas) then
      id = 505
    elseif (cfg%surface_reactions_model /= 'none' .and. cfg%has_qrad .and. cfg%pyrolysis_model == 'none' .and. &
            cfg%has_pyrolysis_gas) then
      id = 506
    else
      id = 502
    endif

  end function gsi_variant

  !> The gsi key set no variant takes, refused by every builder of a gsi face (fluid and dispersed phases) right after
  !> load_bcb_gsi_fluid_config: pyrolysis-model with surface-reactions, the former BC 506 (Arrhenius pyrolysis plus
  !> surface reactions with fixed mass fractions, applied by no solver), now the pyrolysing ablator with its own keys.
  subroutine check_gsi_keys(cfg, name)
    implicit none
    type(bcb_gsi_fluid_config_t), intent(in) :: cfg
    character(*), intent(in)                 :: name
    character(len=12) :: id_txt
    character(len=24) :: txt
    integer :: id

    if (cfg%pyrolysis_model /= 'none' .and. cfg%surface_reactions_model /= 'none') then
      write(*,'(A)') '[ERROR] section ['//trim(name)//'] (gsi): pyrolysis-model and surface-reactions together are '// &
        'no longer a variant: BC 506 is the pyrolysing ablator (surface-reactions, pyrolysis-gas, phi, hv0, qrad); '// &
        'pyrolysis-model alone gives 504'
      stop 1
    endif

    ! binder-volume-fraction: the pyrolysing fuel's (504) only, and in (0, 1]
    if (cfg%has_binder_vf) then
      id = gsi_variant(cfg)
      if (id /= 504) then
        write(id_txt,'(I0)') id
        write(*,'(A)') '[ERROR] key binder-volume-fraction of section ['//trim(name)//']: not honoured by BC '// &
          trim(id_txt)//' (gsi): the binder volume fraction is that of a pyrolysing fuel (504: pyrolysis-model and '// &
          'qrad, no surface-reactions)'
        stop 1
      endif
      if (.not. (cfg%binder_vf > 0.0_R8 .and. cfg%binder_vf <= 1.0_R8)) then
        write(txt,'(ES12.5)') cfg%binder_vf
        write(*,'(A)') '[ERROR] key binder-volume-fraction of section ['//trim(name)//'] (gsi, BC 504): '// &
          trim(adjustl(txt))//' is not in (0, 1]: the share of the fuel volume that pyrolyses (1 an unloaded fuel)'
        stop 1
      endif
    endif
  end subroutine check_gsi_keys

  !> True when the section gives an inlet key of the dispersed phase `phase`: one of the keys that
  !> load_bcb_dp_boundary_config reads, with the phase's name prefix, or its krho profile file
  !> (detect_bc_files). key: the first one found, in that loader's order.
  logical function dp_inlet_key_given(sourceini, section, phase, key) result(given)
    implicit none
    type(file_ini), intent(in)  :: sourceini
    character(*),   intent(in)  :: section
    type(phase_t),  intent(in)  :: phase
    character(*),   intent(out) :: key
    character(len=12), parameter :: names(20) = [character(len=12) :: 'krho', 'kV', 'delta', 'kT', 'gp', 'up', 'vp', &
      'wp', 'Vp', 'Tp', 'rp', 'dp', 'sigmap', 'ds', 'alphap', 'betap', 'rRes', 'Tsat', 'distribution', 'krho-file']
    character(len=129) :: pn
    character(len=:), allocatable :: val
    integer :: i, error

    pn = trim(adjustl(phase%name))
    if (phase%name /= '') pn = trim(pn)//'-'
    given = .false.
    key = ''
    do i = 1, size(names)
      call sourceini%get_string(section_name=section, option_name=trim(pn)//trim(names(i)), val=val, error=error)
      if (error == 0) then
        given = .true.
        key = trim(pn)//trim(names(i))
        return
      endif
    enddo

  end function dp_inlet_key_given

  subroutine load_bcb_dp_boundary_config(sourceini, section, phase, cfg)
    implicit none
    type(file_ini), intent(in)                   :: sourceini
    character(*), intent(in)                     :: section
    type(phase_t), intent(in)                    :: phase
    type(bcb_dp_boundary_config_t), intent(out)  :: cfg

    character(len=129) :: pn
    character(len=128) :: why
    integer :: error, m, npcp, p, i, off, nall

    pn = trim(adjustl(phase%name))
    if (phase%name /= '') pn = trim(pn)//'-'

    ! A key holds one value for every (material, population) pair or one per pair in phase-file
    ! order; material m's populations sit after the first `off` pairs.
    nall = sum(phase%material%npCP(1:phase%material%n))
    off = 0
    allocate(cfg%materials(1:phase%material%n))
    do m = 1, phase%material%n
      npcp = phase%material%npCP(m)
      cfg%materials(m)%npcp = npcp

      allocate(cfg%materials(m)%krho(1:npcp))
      allocate(cfg%materials(m)%kV(1:npcp))
      allocate(cfg%materials(m)%delta(1:npcp))
      allocate(cfg%materials(m)%kT(1:npcp))
      allocate(cfg%materials(m)%gp(1:npcp))
      allocate(cfg%materials(m)%up(1:npcp))
      allocate(cfg%materials(m)%vp(1:npcp))
      allocate(cfg%materials(m)%wp(1:npcp))
      allocate(cfg%materials(m)%velocity_magnitude(1:npcp))
      allocate(cfg%materials(m)%Tp(1:npcp))
      allocate(cfg%materials(m)%rp(1:npcp))
      allocate(cfg%materials(m)%sigmap(1:npcp))
      allocate(cfg%materials(m)%ds(1:npcp))
      allocate(cfg%materials(m)%alphap(1:npcp))
      allocate(cfg%materials(m)%betap(1:npcp))
      allocate(cfg%materials(m)%rRes(1:npcp))
      allocate(cfg%materials(m)%Tsat(1:npcp))
      allocate(cfg%materials(m)%distribution(1:npcp))

      cfg%materials(m)%krho = 0.0_R8
      cfg%materials(m)%kV = 1.0_R8
      cfg%materials(m)%delta = 0.0_R8
      cfg%materials(m)%kT = 1.0_R8
      cfg%materials(m)%gp = 0.0_R8
      cfg%materials(m)%up = 0.0_R8
      cfg%materials(m)%vp = 0.0_R8
      cfg%materials(m)%wp = 0.0_R8
      cfg%materials(m)%velocity_magnitude = 0.0_R8
      cfg%materials(m)%Tp = 0.0_R8
      cfg%materials(m)%rp = 0.0_R8
      cfg%materials(m)%sigmap = 0.0_R8
      cfg%materials(m)%ds = 0.0_R8
      cfg%materials(m)%alphap = huge(1.0_R8)
      cfg%materials(m)%betap = huge(1.0_R8)
      cfg%materials(m)%rRes = 0.0_R8
      cfg%materials(m)%Tsat = 0.0_R8
      cfg%materials(m)%distribution = ''
      cfg%materials(m)%has_gp = .false.
      cfg%materials(m)%kV_given = .false.

      call get_population_reals(sourceini, section, trim(pn)//'krho', off, nall, cfg%materials(m)%krho, error)
      call get_population_reals(sourceini, section, trim(pn)//'kV',   off, nall, cfg%materials(m)%kV, error)
      cfg%materials(m)%kV_given = error == 0
      ! delta >= 0 and finite: the registry row (L2, L3), checked before this loader runs
      call get_population_reals(sourceini, section, trim(pn)//'delta', off, nall, cfg%materials(m)%delta, error)
      cfg%materials(m)%delta = cfg%materials(m)%delta * 1.0e-2_R8   ! cm -> m, as ds
      call get_population_reals(sourceini, section, trim(pn)//'kT',   off, nall, cfg%materials(m)%kT, error)
      call get_population_reals(sourceini, section, trim(pn)//'gp',   off, nall, cfg%materials(m)%gp, error)
      cfg%materials(m)%has_gp = error == 0
      call get_population_reals(sourceini, section, trim(pn)//'up',   off, nall, cfg%materials(m)%up, error)
      call get_population_reals(sourceini, section, trim(pn)//'vp',   off, nall, cfg%materials(m)%vp, error)
      call get_population_reals(sourceini, section, trim(pn)//'wp',   off, nall, cfg%materials(m)%wp, error)
      call get_population_reals(sourceini, section, trim(pn)//'Vp',   off, nall, cfg%materials(m)%velocity_magnitude, error)
      if (error /= 0) then
        cfg%materials(m)%velocity_magnitude = sqrt(cfg%materials(m)%up**2 + &
                                                   cfg%materials(m)%vp**2 + &
                                                   cfg%materials(m)%wp**2)
      endif
      call get_population_reals(sourceini, section, trim(pn)//'Tp',   off, nall, cfg%materials(m)%Tp, error)
      call get_population_reals(sourceini, section, trim(pn)//'rp',   off, nall, cfg%materials(m)%rp, error)
      call get_population_reals(sourceini, section, trim(pn)//'dp',   off, nall, cfg%materials(m)%rp, error)
      if (error == 0) cfg%materials(m)%rp = 0.5_R8 * cfg%materials(m)%rp
      call get_population_reals(sourceini, section, trim(pn)//'sigmap', off, nall, cfg%materials(m)%sigmap, error)
      call get_population_reals(sourceini, section, trim(pn)//'ds',     off, nall, cfg%materials(m)%ds, error)
      if (error /= 0) cfg%materials(m)%ds = 0.0_R8
      cfg%materials(m)%ds = cfg%materials(m)%ds * 1.0e-2_R8   ! cm -> m (matches global [IGLOO-BC] ds; NB: dp/rp are NOT converted)
      call get_population_reals(sourceini, section, trim(pn)//'alphap', off, nall, cfg%materials(m)%alphap, error)
      call get_population_reals(sourceini, section, trim(pn)//'betap',  off, nall, cfg%materials(m)%betap, error)
      call get_population_reals(sourceini, section, trim(pn)//'rRes',   off, nall, cfg%materials(m)%rRes, error)
      call get_population_reals(sourceini, section, trim(pn)//'Tsat',   off, nall, cfg%materials(m)%Tsat, error)
      call get_population_words(sourceini, section, trim(pn)//'distribution', off, nall, cfg%materials(m)%distribution, error)

      ! Resolve the size-distribution law for each population (string written to
      ! the BC file, interpreted by the solver). sigmap==0 turns a law name (or an
      ! unset entry) into a Dirac delta; otherwise default to LogNormal when unset.
      ! Any other entry is a size-distribution file, kept whatever sigmap is.
      do p = 1, npcp
        if (len_trim(cfg%materials(m)%distribution(p)) == len(cfg%materials(m)%distribution(p))) then
          write(*,'(A)') '[ERROR] invalid "distribution" in section ['//trim(section)//']: "'// &
                         trim(cfg%materials(m)%distribution(p))//'"'
          write(*,'(A,I0,A,I0,A)') '        population ', p, ' - a path of ', &
                         len(cfg%materials(m)%distribution(p)), ' characters or more (the solver reads at most 255).'
          error stop
        endif
        if (cfg%materials(m)%sigmap(p) == 0.0_R8 .and. is_size_law(cfg%materials(m)%distribution(p))) then
          cfg%materials(m)%distribution(p) = 'Dirac'
        elseif (len_trim(cfg%materials(m)%distribution(p)) == 0) then
          cfg%materials(m)%distribution(p) = 'LogNormal'
        else
          select case (lowercase(trim(adjustl(cfg%materials(m)%distribution(p)))))
          case ('dirac');        cfg%materials(m)%distribution(p) = 'Dirac'
          case ('normal');       cfg%materials(m)%distribution(p) = 'Normal'
          case ('lognormal');    cfg%materials(m)%distribution(p) = 'LogNormal'
          case ('rosinrammler'); cfg%materials(m)%distribution(p) = 'RosinRammler'
          case default
            ! Not a keyword: must be a path to an existing two-column numeric file.
            if (.not. is_two_column_file(trim(adjustl(cfg%materials(m)%distribution(p))), why)) then
              write(*,'(A)') '[ERROR] invalid "distribution" in section ['//trim(section)//']: "'// &
                             trim(cfg%materials(m)%distribution(p))//'"'
              write(*,'(A,I0,A)') '        population ', p, &
                             ' - expected Normal/LogNormal/RosinRammler/Dirac or a two-column numeric file.'
              write(*,'(A)') '        '//trim(why)
              error stop
            endif
            cfg%materials(m)%distribution(p) = adjustl(cfg%materials(m)%distribution(p))
          end select
        endif
      enddo

      if (all(cfg%materials(m)%rRes == 0.0_R8)) cfg%materials(m)%rRes = cfg%materials(m)%rp
      off = off + npcp
    enddo
  end subroutine load_bcb_dp_boundary_config

  ! True for an unset "distribution" or one of the law names; any other entry is a file.
  logical function is_size_law(word) result(law)
    implicit none
    character(*), intent(in) :: word

    select case (lowercase(trim(adjustl(word))))
    case ('', 'dirac', 'normal', 'lognormal', 'rosinrammler')
      law = .true.
    case default
      law = .false.
    end select
  end function is_size_law

  ! Returns .true. iff `path` is a size-distribution table the solver accepts: every
  ! non-blank, non-comment line holds exactly two finite numbers, the particle radius [m]
  ! (positive, strictly increasing) and its mass fraction (>= 0, positive sum), >=1 data
  ! row. Otherwise `why` says which rule failed.
  logical function is_two_column_file(path, why) result(ok)
    implicit none
    character(*), intent(in)  :: path
    character(*), intent(out) :: why
    integer             :: u, ios, nline, nrows
    logical             :: exists
    character(len=1024) :: line
    real(R8)            :: v(2), rprev, msum

    ok = .false.
    why = ''
    inquire(file=path, exist=exists)
    if (.not. exists) then
      why = 'no such file'
      return
    endif
    open(newunit=u, file=path, status='old', action='read', iostat=ios)
    if (ios /= 0) then
      why = 'the file cannot be opened'
      return
    endif
    nline = 0
    nrows = 0
    rprev = 0.0_R8
    msum = 0.0_R8
    do
      read(u, '(A)', iostat=ios) line
      if (is_iostat_end(ios)) exit
      if (ios /= 0) then
        why = 'the file cannot be read'
        exit
      endif
      nline = nline + 1
      line = adjustl(line)
      if (len_trim(line) == 0) cycle
      if (scan(line(1:1), '#!;') /= 0) cycle
      if (.not. two_numbers(line, v)) then
        write(why,'(A,I0,A)') 'line ', nline, ': not exactly two numbers (particle radius [m], mass fraction)'
      elseif (nrows == 0 .and. .not. v(1) > 0.0_R8) then
        write(why,'(A,I0,A)') 'line ', nline, ': the particle radius is not positive'
      elseif (nrows > 0 .and. .not. v(1) > rprev) then
        write(why,'(A,I0,A)') 'line ', nline, ': the particle radius does not increase'
      elseif (v(2) < 0.0_R8) then
        write(why,'(A,I0,A)') 'line ', nline, ': the mass fraction is negative'
      endif
      if (len_trim(why) > 0) exit
      nrows = nrows + 1
      rprev = v(1)
      msum = msum + v(2)
    enddo
    close(u)
    if (len_trim(why) > 0) return
    if (nrows == 0) then
      why = 'no data line'
    elseif (.not. msum > 0.0_R8) then
      why = 'the mass fractions sum to zero'
    else
      ok = .true.
    endif
  end function is_two_column_file

  ! True when `line` holds exactly two finite numbers separated by blanks, tabs or a comma.
  logical function two_numbers(line, v) result(ok)
    use, intrinsic :: ieee_arithmetic, only: ieee_is_finite
    implicit none
    character(*), intent(in)  :: line
    real(R8),     intent(out) :: v(2)
    integer :: i, n, a, ios, last

    ok = .false.
    v = 0.0_R8
    n = 0
    a = 0
    last = len_trim(line)
    do i = 1, last + 1
      if (i <= last) then
        if (index(' ,'//achar(9), line(i:i)) == 0) then
          if (a == 0) a = i
          cycle
        endif
      endif
      if (a == 0) cycle
      n = n + 1
      if (n > 2) return
      if (scan(line(a:i-1), '/*') > 0) return      ! list-directed end of input / repeat count
      read(line(a:i-1), *, iostat=ios) v(n)
      if (ios /= 0) return
      if (.not. ieee_is_finite(v(n))) return
      a = 0
    enddo
    ok = n == 2
  end function two_numbers

  subroutine load_bcb_unwrapped_config(sourceini, section, cfg)
    implicit none
    type(file_ini), intent(in)          :: sourceini
    character(*), intent(in)            :: section
    type(bcb_unwrapped_config_t), intent(out) :: cfg

    integer :: error

    cfg%linefile = 'null'
    cfg%center = 0.0_R8
    cfg%strip_j_face = 1
    cfg%has_linefile = .false.
    cfg%has_center = .false.

    call sourceini%get(section_name=section, option_name='face', val=cfg%face, error=error)
    call sourceini%get(section_name=section, option_name='line-file', val=cfg%linefile, error=error)
    cfg%has_linefile = error == 0
    call sourceini%get(section_name=section, option_name='center', val=cfg%center, error=error)
    cfg%has_center = error == 0
    call sourceini%get(section_name=section, option_name='strip-j-face', val=cfg%strip_j_face, error=error)
    if (error /= 0) cfg%strip_j_face = 1
    call sourceini%get(section_name=section, option_name='axis', val=cfg%axis, error=error)
    if (error /= 0) cfg%axis = ''
    ! the admitted values (auto, x, y, z) and n-repeat >= 1 (an integer: '4.0' or 'four' are refused
    ! as non-numbers) are the registry rows, checked by input_keys_check_section before this loader
    cfg%axis = lowercase(trim(adjustl(cfg%axis)))
    if (trim(cfg%axis) == 'auto') cfg%axis = ''
    call sourceini%get(section_name=section, option_name='n-repeat', val=cfg%n_repeat, error=error)
    if (error /= 0) cfg%n_repeat = 1

  end subroutine load_bcb_unwrapped_config

  subroutine write_bcb_registry_markdown(filename, keys_only)
    use ir_precision
    use input_keys_mod, only: input_keys_snapshot
    implicit none
    character(*), intent(in), optional :: filename
    logical, intent(in), optional      :: keys_only   ! .true.: snapshot the keys for input_keys_mod, no file

    type(registry_t) :: bcb_registry
    type(atlas_parameters_t), target :: atlas_cfg
    type(config_composition_doc_t), target :: composition_cfg
    type(config_velocity_t), target :: velocity_cfg
    type(config_turbulence_t), target :: turbulence_cfg
    character(len=llen), target :: phase_name
    character(len=50), target :: face_name
    character(len=20), target :: bc_type
    character(len=20), target :: dp_axis_type
    character(len=7), target :: direction
    character(len=50), target :: patch_name
    real(R8), target :: patch_range(4)
    integer, target :: periodic_blocks(2)
    integer, target :: periodic_faces(2)
    character(len=llen), target :: manifold_faces
    real(R8), target :: manifold_real
    integer, target :: unwrapped_int
    character(len=7), target :: file_direction
    type(bcb_wall_fluid_config_t), target :: wall_fluid_cfg
    type(bcb_wall_solid_config_t), target :: wall_solid_cfg
    type(bcb_ablating_config_t), target :: ablating_cfg
    type(bcb_gsi_fluid_config_t), target :: gsi_cfg
    type(bcb_ig_boundary_config_t), target :: ig_cfg
    real(R8), target :: dp_scalar(3)
    character(len=32), target :: time_file
    logical, target :: periodic
    real(R8), target :: relaxation_factor
    real(R8), target :: nozzle_scalar
    logical, target :: plate_full
    real(R8), target :: plate_z
    character(len=llen) :: fileout
    integer :: ff

    atlas_cfg%input_file = 'input.ini'
    atlas_cfg%bc_force_connect = .true.
    atlas_cfg%bc_chimera = .false.
    composition_cfg%eq_og = .false.
    composition_cfg%eq_cea_file = ''
    composition_cfg%eq_cea_section = 1
    composition_cfg%y_species = 0.0_R8
    phase_name = ''
    face_name = ''
    bc_type = MARKER_NULL
    dp_axis_type = ''
    direction = ''
    patch_name = ''
    patch_range = 0.0_R8
    periodic_blocks = 0
    periodic_faces = 0
    manifold_faces = ''
    manifold_real = 0.0_R8
    unwrapped_int = 1
    file_direction = ''
    wall_fluid_cfg = bcb_wall_fluid_config_t()
    wall_solid_cfg = bcb_wall_solid_config_t()
    ablating_cfg = bcb_ablating_config_t()
    gsi_cfg = bcb_gsi_fluid_config_t()
    ig_cfg = bcb_ig_boundary_config_t()
    dp_scalar = 0.0_R8
    time_file = 'none'
    periodic = .false.
    relaxation_factor = 1.0_R8
    nozzle_scalar = 0.0_R8
    plate_full = .false.
    plate_z = 1.0_R8

    call add_atlas_registry_entries(bcb_registry, 'BCB', atlas_cfg)

    call bcb_registry%add('BCB-Block*', 'phase', phase_name, '','Space-separated phase names. Blank means all phases.', '', .false.)
    do ff = 1, max_faces
      call bcb_registry%add('BCB-Block*', 'face'//trim(str(.true.,ff)), &
                            face_name, '', 'Boundary section name assigned to face '// &
                            trim(str(.true.,ff))//'.', '', .false.)
    enddo

    call bcb_registry%add('bc-section', 'type', bc_type, MARKER_NULL,'Boundary-condition type for the named section.', boundary_type_list(),.false.)
    ! no allowed set here: the word is checked where it is read (dispersed_axis_override), whose
    ! message names both accepted words
    call bcb_registry%add('bc-section', '<phase>-type', dp_axis_type, '', 'Dispersed phase on a face of type '// &
                          'axisymmetric: outlet lets that phase leave through the axis (BC 400 in its file), '// &
                          'symmetry mirrors it at the axis (BC 300); the other phases keep 200. Read nowhere else.', &
                          '', .false.)
    call bcb_registry%add('bc-section', 'direction', direction, '', 'Patch directions using x,y,z,r,t,i,j,k.', '', .false.)
    call bcb_registry%add('bc-section', 'patch<n>', patch_name, '', 'Named sub-patch section used by multipatch boundaries.', '', .false.)
    call bcb_registry%add('bc-section', 'range<n>', patch_range, '0.0', 'Sub-patch limits associated with patch<n>.', '', .false.)
    call bcb_registry%add('bc-section', 'blocks', periodic_blocks, '0', 'Periodic source and destination block indices.', '', .false.)
    call bcb_registry%add('bc-section', 'faces', periodic_faces, '0', 'Periodic source and destination face indices.', '', .false.)
    call bcb_registry%add('bc-section', 'outlet', manifold_faces, '', 'Manifold: the faces where the gas leaves the'// &
                          ' domain into it, as block:face pairs (deck block numbers; e.g. 1:2, 3:2). Required.', '', .false.)
    call bcb_registry%add('bc-section', 'inlet', manifold_faces, '', 'Manifold: the faces where the gas comes back'// &
                          ' in, as block:face pairs. Required.', '', .false.)
    call bcb_registry%add('bc-section', 'K', manifold_real, '0.0', 'Manifold: loss coefficient on the dynamic head'// &
                          ' of the outlet faces (p0_in = p0-ratio (p0_out - K q_out)).', '>=0', .false.)
    call bcb_registry%add('bc-section', 'mdot-ratio', manifold_real, '1.0', 'Manifold: mass flow of the inlet faces'// &
                          ' over that of the outlet faces (one element out of N, a bleed).', '', .false.)
    call bcb_registry%add('bc-section', 'p0-ratio', manifold_real, '1.0', 'Manifold: total pressure of the inlet'// &
                          ' faces over that of the outlet faces (a turbine between them).', '', .false.)
    call bcb_registry%add('bc-section', 'dh0', manifold_real, '0.0', 'Manifold: total enthalpy taken out between'// &
                          ' the outlet and the inlet faces [J/kg] (the specific work of a turbine).', '', .false.)
    call bcb_registry%add('bc-section', 'file-direction', file_direction, '','Coordinate or index directions used by varying BC files.', '', .false.)
    call bcb_registry%add('bc-section', 'range-file', patch_name, '', 'File of the injector plate patches (with inner-patch and outer-patch).', '', .false.)
    call bcb_registry%add('bc-section', 'inner-patch', patch_name, '', 'Section applied inside the range-file patches.', '', .false.)
    call bcb_registry%add('bc-section', 'outer-patch', patch_name, '', 'Section applied outside the range-file patches.', '', .false.)
    call bcb_registry%add('bc-section', 'full-plate', plate_full, 'F', 'With range-file: T maps the face as a full'// &
                          ' injector plate of square sectors, F maps the injectors of the range-file one by one.', '', .false.)
    call bcb_registry%add('bc-section', 'z-hydra', plate_z, '1.0', 'With range-file and full-plate = F: depth of'// &
                          ' the pure 2-D (x,y) mesh in the equivalent radius A/(2 z-hydra) of each injector'// &
                          ' (injector_data_block<b>_face<f>.dat).', '', .false.)

    call add_composition_registry_entries(bcb_registry, 'bc-section', composition_cfg)

    call add_velocity_registry_entries(bcb_registry, 'bc-section', velocity_cfg)
    call add_turbulence_registry_entries(bcb_registry, 'bc-section', turbulence_cfg, boundary=.true.)
    call add_gsi_entries()
    call add_ig_entries()
    call add_wall_entries()
    call add_dp_entries()
    call add_variable_file_entries()

    if (present(filename)) then
      fileout = filename
    else
      fileout = 'bcb-input.md'
    endif

    call input_keys_snapshot(bcb_registry, 'BCB')
    if (present(keys_only)) then
      if (keys_only) return
    endif

    call bcb_registry%generate_markdown(trim(fileout), 'BCB Input Parameters', preamble= &
      'Units: every value is SI (Pa, K, J/kg, kg m^-2 s^-1 for `g`, m/s, rad), with two exceptions: `ds` and `delta` '// &
      'are in cm (converted to m), and the angle `t` of `direction` is in degrees in `range`/`range<n>` and in the '// &
      '`*-file` profiles (converted to rad). `alphap` and `betap` are written into the record as given.')

  contains

    subroutine add_ig_entries()
      call bcb_registry%add('bc-section', 'mach', ig_cfg%mach, '0.0','Ideal-gas Mach number.', '', .false.)
      call bcb_registry%add('bc-section', 'p0', ig_cfg%p0, '0.0', 'Ideal-gas stagnation pressure.', '', .false.)
      call bcb_registry%add('bc-section', 'T0', ig_cfg%T0, '0.0', 'Ideal-gas stagnation temperature.', '', .false.)
      call bcb_registry%add('bc-section', 'h0', ig_cfg%h0, '0.0', 'Ideal-gas stagnation enthalpy.', '', .false.)
      call bcb_registry%add('bc-section', 'T', ig_cfg%T, '0.0', 'Ideal-gas static temperature.', '', .false.)
      call bcb_registry%add('bc-section', 'g', ig_cfg%g, '0.0', 'Mass flux for inlet boundaries.', '', .false.)
      call bcb_registry%add('bc-section', 'p', ig_cfg%p, '0.0', 'Static pressure for outlet or far-field boundaries.', '', .false.)
      call bcb_registry%add('bc-section', 'p0-time-file', ig_cfg%p0_time_file, 'none', 'Time-series file for total pressure (two columns: time [s], p0 [Pa]).', '', .false.)
      call bcb_registry%add('bc-section', 'p-time-file', ig_cfg%p_time_file, 'none', 'Time-series file for static'// &
                            ' pressure, which no BC record carries: BCB writes nothing for it.', '', .false.)
      call bcb_registry%add('bc-section', 'time-file', time_file, 'none', 'Time-series file of full boundary state.', '', .false.)
      call bcb_registry%add('bc-section', 'periodic', periodic, 'F', 'Treat a time-file series as periodic.', '', .false.)
      call bcb_registry%add('bc-section', 'rf', relaxation_factor, '1.0', 'Boundary relaxation factor'// &
                            ' (MOSE uses it on BC 404, 405, 406 and 408 only).', '', .false.)
      call bcb_registry%add('bc-section', 'Ae_At', nozzle_scalar, '0.0', 'Nozzle exit-to-throat area ratio (0 = not given).', '0 or >=1', .false.)
      call bcb_registry%add('bc-section', 'psub', nozzle_scalar, '0.0', 'Nozzle (BC 420) exit pressure of the just-choked subsonic solution; given with g and psup, or computed from Ae_At.', '', .false.)
      call bcb_registry%add('bc-section', 'psup', nozzle_scalar, '0.0', 'Nozzle (BC 420) design exit pressure of the supersonic expansion; given with g and psub, or computed from Ae_At.', '', .false.)
      call bcb_registry%add('bc-section', 'a1-a3', nozzle_scalar, '0.0', 'Borda injector throat-to-face area ratio A1/A3: nonzero selects the Borda choked injector (BC 421, Q2D solver, 2D meshes only); 0 = not given.', '[0,1]', .false.)
      call bcb_registry%add('bc-section', 'line-file', patch_name, 'none', 'Unwrapped (2D) time record mapped onto the 3D face; BCB then writes time-file (angular mapping, see bc-types).', '', .false.)
      call bcb_registry%add('bc-section', 'center', dp_scalar, '0.0', 'Cylinder axis point x y z of the line-file mapping (required with line-file).', '', .false.)
      call bcb_registry%add('bc-section', 'strip-j-face', unwrapped_int, '1', 'Node row of the line-file zone used as the strip.', '>=1', .false.)
      call bcb_registry%add('bc-section', 'axis', patch_name, 'auto', 'Cylinder axis of the line-file mapping; auto = dominant component of the mean inward normal of the face.', 'auto<br>x<br>y<br>z', .false.)
      call bcb_registry%add('bc-section', 'n-repeat', unwrapped_int, '1', 'Sector strips: the line-file covers 2 pi / n-repeat of the face and is repeated n-repeat times around it.', '>=1', .false.)
    end subroutine add_ig_entries

    subroutine add_wall_entries()
      call bcb_registry%add('bc-section', 'q', wall_fluid_cfg%q, '0.0', 'Prescribed wall heat flux.', '', .false.)
      call bcb_registry%add('bc-section', 'T', wall_fluid_cfg%T, '0.0', 'Prescribed wall temperature.', '', .false.)
      call bcb_registry%add('bc-section', 'ks', wall_fluid_cfg%ks, '0.0', 'Wall roughness height.', '', .false.)
      call bcb_registry%add('bc-section', 'eps', wall_fluid_cfg%eps, '0.0', 'Wall emissivity.', '', .false.)

      call bcb_registry%add('bc-section', 'q', wall_solid_cfg%q, '0.0', 'Prescribed wall heat flux.', '', .false.)
      call bcb_registry%add('bc-section', 'T', wall_solid_cfg%T, '0.0', 'Prescribed wall temperature.', '', .false.)
      call bcb_registry%add('bc-section', 'q-time-file', wall_solid_cfg%q_timefile, 'none', 'Time-series file for wall heat flux.','', .false.)
      call bcb_registry%add('bc-section', 'T-time-file', wall_solid_cfg%T_timefile, 'none', 'Time-series file for wall temperature.', '', .false.)
      call bcb_registry%add('bc-section', 'qrad', wall_solid_cfg%qrad, '0.0', 'Radiative heat flux.', '', .false.)
      call bcb_registry%add('bc-section', 'hconv', wall_solid_cfg%hconv, '0.0', 'Convective heat-transfer coefficient.', '', .false.)
      call bcb_registry%add('bc-section', 'Tref', wall_solid_cfg%Tref, '0.0', 'Reference temperature for convection.', '', .false.)
      call bcb_registry%add('bc-section', 'eps', wall_solid_cfg%eps, '0.0', 'Wall emissivity.', '', .false.)

      ! FUSS ablating wall (BC 306 on a wall, 307 on a connection of a solid phase)
      call bcb_registry%add('bc-section', 'ablating', ablating_cfg%ablating, 'F', 'Solid phase (FUSS): T on a wall writes'// &
                            ' the ablating wall BC 306 (lambda, Tinf, bprime-file, env-file); T on a connection writes BC'// &
                            ' 307, the FUSS side of a FUSS-MOSE interface (Tinf, bprime-file), whose gas side stays 103.', &
                            '', .false.)
      call bcb_registry%add('bc-section', 'lambda', ablating_cfg%lambda, '0.0', 'Blowing-correction exponent of the'// &
                            ' ablating wall (BC 306); 0 = no correction.', '>=0', .false.)
      call bcb_registry%add('bc-section', 'Tinf', ablating_cfg%Tinf, '0.0', 'Background temperature of the re-radiation'// &
                            ' of the ablating wall (BC 306, 307).', '>0', .false.)
      call bcb_registry%add('bc-section', 'bprime-file', ablating_cfg%bprime_file, 'none', "B' table of the ablating wall"// &
                            ' (BC 306, 307): bare file name, opened by the solver under INPUT/; none = no table (306 only,'// &
                            ' every env row with chem = 0).', '', .false.)
      call bcb_registry%add('bc-section', 'env-file', ablating_cfg%env_file, 'none', 'Environment time table of the'// &
                            ' ablating wall (BC 306): bare file name, opened by the solver under INPUT/.', '', .false.)
    end subroutine add_wall_entries

    subroutine add_dp_entries()
      call bcb_registry%add('bc-section', 'krho', dp_scalar, '0.0', 'Density ratios for dispersed populations.', '', .false.)
      call bcb_registry%add('bc-section', 'kV', dp_scalar, '1.0', 'Velocity scaling factors for dispersed populations.', '', .false.)
      call bcb_registry%add('bc-section', 'delta', dp_scalar, '0.0', 'Acceleration length of the injected particles '// &
                            '(cm; converted to m): > 0 replaces kV by the speed ratio a particle released at rest '// &
                            'reaches over this distance (solver''s drag law). Given > 0 for every population of the '// &
                            'phase, the record 401 becomes 411 and 403 becomes 413, with delta in field 2; not used by '// &
                            '402.', '>=0', .false.)
      call bcb_registry%add('bc-section', 'kT', dp_scalar, '1.0', 'Temperature scaling factors for dispersed populations.','', .false.)
      call bcb_registry%add('bc-section', 'gp', dp_scalar, '0.0', 'Mass flux per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'up', dp_scalar, '0.0', 'x-velocity component per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'vp', dp_scalar, '0.0', 'y-velocity component per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'wp', dp_scalar, '0.0', 'z-velocity component per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'Vp', dp_scalar, '0.0', 'Velocity magnitude per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'Tp', dp_scalar, '0.0', 'Temperature per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'rp', dp_scalar, '0.0', 'Particle radii per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'dp', dp_scalar, '0.0', 'Particle diameters per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'sigmap', dp_scalar, '0.0', 'Particle dispersion widths.', '', .false.)
      call bcb_registry%add('bc-section', 'distribution', patch_name, '', 'Size-distribution law of a dispersed '// &
                            'population (prefixed by the phase name: <phase>-distribution): Dirac, Normal, LogNormal, '// &
                            'RosinRammler, or the path of a file of size classes, one per line: particle radius [m] and '// &
                            'mass fraction (the solver normalises the fractions and reads the table as a histogram). '// &
                            'With sigmap = 0 a law name gives Dirac; a file is kept whatever sigmap is.', '', .false.)
      call bcb_registry%add('bc-section', 'ds', dp_scalar, '0.0', 'Injection-point spacing per dispersed population (cm; converted to m).', '', .false.)
      call bcb_registry%add('bc-section', 'alphap', dp_scalar, '0.0', 'Primary injection angle per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'betap', dp_scalar, '0.0', 'Secondary injection angle per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'rRes', dp_scalar, '0.0', 'Residual radius per dispersed population.', '', .false.)
      call bcb_registry%add('bc-section', 'Tsat', dp_scalar, '0.0', 'Saturation temperature per dispersed population.', '', .false.)
      ! read by get_population_reals (common/ini_values.f90), one token per (material, population) pair
      call bcb_registry%set_per_population('bc-section', [character(len=6) :: 'krho', 'kV', 'delta', 'kT', 'gp', 'up', &
                                           'vp', 'wp', 'Vp', 'Tp', 'rp', 'dp', 'sigmap', 'ds', 'alphap', 'betap', &
                                           'rRes', 'Tsat'])
    end subroutine add_dp_entries

    subroutine add_gsi_entries()
      call bcb_registry%add('bc-section', 'surface-reactions', gsi_cfg%surface_reactions_model, 'none', 'Surface-reactions model for GSI boundaries.', '', .false.)
      call bcb_registry%add('bc-section', 'pyrolysis-model', gsi_cfg%pyrolysis_model, 'none', 'Pyrolysis model for GSI boundaries.', '', .false.)
      call bcb_registry%add('bc-section', 'pyrolysis-gas', gsi_cfg%pyrolysis_gas, '', 'Pyrolysing ablator (BC 506, with '// &
        'surface-reactions and qrad): name of a [GPB-Pyrolysis<n>] table; the record carries its position in '// &
        '<phase>-pyrolysis.dat (case directory, else fromATLAStoSolver/).', '', .false.)
      call bcb_registry%add('bc-section', 'phi', gsi_cfg%phi, '0.0', 'Pyrolysing ablator (BC 506): mdot_pg/mdot_ch = '// &
        'rho_v/rho_ch - 1, the pyrolysis-gas mass flux per unit char mass flux; required (or phi-file).', '>=0', .false.)
      call bcb_registry%add('bc-section', 'hv0', gsi_cfg%hv0, '0.0', 'Pyrolysing ablator (BC 506): enthalpy of the virgin '// &
        'material at the undisturbed temperature [J/kg], on the datum of the gas tables (elements 0 at 298.15 K); '// &
        'required (or hv0-file).', '', .false.)
      call bcb_registry%add('bc-section', 'binder-volume-fraction', gsi_cfg%binder_vf, '1.0', 'Pyrolysing fuel (BC 504): '// &
        'binder volume fraction of a fuel loaded with a condensed phase, in (0, 1]; the solver takes the pyrolysis '// &
        'law times it (last field of the record). 1, the default: an unloaded fuel. The condensed phase is injected '// &
        'with <phase>-krho.', '', .false.)
      call bcb_registry%add('bc-section', 'cp', gsi_cfg%cp, '0.0', 'GSI boundary specific heat.', '', .false.)
      call bcb_registry%add('bc-section', 'Ti', gsi_cfg%Ti, '0.0', 'GSI boundary ignition temperature.', '', .false.)
      call bcb_registry%add('bc-section', 'dh', gsi_cfg%dh, '0.0', 'GSI boundary heat of reaction.', '', .false.)
      call add_turbulence_registry_entries(bcb_registry, 'bc-section', gsi_cfg%turbulence, boundary=.true.)
      call bcb_registry%add('bc-section', 'a', gsi_cfg%a, '0.0', 'Burn-rate coefficient a of r = a (p/pRef)^n [m/s] '// &
        'of a solid-propellant grain (BC 502), required: the key or an a-file; a = 0 is a surface '// &
        'that does not burn (grain-wall = T).', '', .false.)
      call bcb_registry%add('bc-section', 'n', gsi_cfg%n, '0.0', 'Burn-rate pressure exponent.', '', .false.)
      call bcb_registry%add('bc-section', 'pRef', gsi_cfg%pRef, '1.0', 'Reference pressure for the burn law.', '', .false.)
      call bcb_registry%add('bc-section', 'rhoGrain', gsi_cfg%rhoGrain, '0.0', 'Solid propellant density.', '', .false.)
      call bcb_registry%add('bc-section', 'SF', gsi_cfg%SF, '1.0',  'Scale factor for the grain propellant.', '', .false.)
      call bcb_registry%add('bc-section', 'grain-wall', gsi_cfg%grain_wall, 'F', 'How the solver applies a grain (BC 502, '// &
        'the mode of its record): T, a wall that blows the products in (mode 1); F, the default, the mass-flux inlet '// &
        '(mode 2) with the mass flux of the burn law and the turbulence keys of the section (nuTilde; k, omega; Rij, '// &
        'omega), as the inlets 401-404. Taf is the total temperature of the products in both.', '', .false.)
    end subroutine add_gsi_entries

    subroutine add_variable_file_entries()
      integer :: i

      do i = 1, n_variable_file_keys
        call bcb_registry%add('bc-section', trim(variable_file_keys(i))//'-file', &
                              patch_name, '', 'ASCII file providing varying values for '// &
                              trim(variable_file_keys(i))//'.', '', .false.)
      enddo
    end subroutine add_variable_file_entries

    function boundary_type_list() result(allowed)
      character(len=160) :: allowed

      allowed = trim(MARKER_NULL)//'<br>'//trim(MARKER_AXIS)//'<br>'//trim(MARKER_EXTRA)//'<br>'// &
                trim(MARKER_CONN)//'<br>'//trim(MARKER_Chim)//'<br>'//trim(MARKER_SYM)//'<br>'// &
                trim(MARKER_PER)//'<br>'//trim(MARKER_WALL)//'<br>'//trim(MARKER_INLET)//'<br>'// &
                trim(MARKER_OUTLET)//'<br>'//trim(MARKER_MANIFOLD)//'<br>'//trim(MARKER_GSI)
    end function boundary_type_list

  end subroutine write_bcb_registry_markdown

end module bcb_config_mod