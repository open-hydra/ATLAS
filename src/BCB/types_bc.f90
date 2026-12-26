module bc_mod
  use, intrinsic :: iso_fortran_env, only : I4 => int32, R8 => real64
  use global_mod
  use bc_names_mod
  use phase_mod
  use finer,        only: file_ini
  implicit none
  private

  !> Boundary data of ONE dispersed phase on a face/cell. bc_t holds one slot per
  !> dispersed phase built on it, found by exact phase name (dp_slot).
  type, public :: dp_slot_t
    character(len=128)         :: phase_name = ''
    integer                    :: id = 0
    integer                    :: n  = 0
    real(8),       allocatable :: properties(:,:,:)     ! material x population x property
    character(llen), allocatable :: distribution(:,:)  ! material x population
    real(8),       allocatable :: ds(:,:)              ! material x population (meters)
    ! 411 and 413 are 401 and 403 with delta in field 2: what is said of 401 (403) holds for 411 (413)
    real(8)                    :: krho_sum = 0.0d0     ! a 401 record: the sum of its krho over the (material, population) pairs
    real(8)                    :: krho_min = 0.0d0     ! a 401 record: its smallest krho, or 0
    real(8)                    :: gp_sum = 0.0d0       ! a 402/403 record: the sum of its gp over the (material, population) pairs
    real(8)                    :: gp_min = 0.0d0       ! a 402/403 record: its smallest gp, or 0
    real(8)                    :: g_fixed = 0.0d0      ! a 401 record: G, the sum of gp over the 402/403 records of the cell
    logical                    :: mixed = .false.      ! a 401 record: krho divided by 1 - krho_tot already (mix_dp_inlets)
  end type dp_slot_t

  type, public:: bc_t
    ! General
    character(len=20)          :: name
    character(len=20)          :: definition
    integer                    :: gp_id=0
    logical                    :: time_varying=.false.
    ! Connection info
    integer                    :: ci_n=0
    integer, allocatable       :: ci_properties(:)
    integer                    :: connection(4)=0
    logical                    :: adj_assigned=.false.
    real(8)                    :: ci_ks=0.0d0      ! roughness seen by the fluid on a 103/104 interface
    integer                    :: partner=0        ! block (index in the mesh) a 101/103 cell is matched to (find_connect)
    ! Ideal gas
    integer                    :: ig_id=0
    integer                    :: ig_n=0
    character(32), allocatable :: ig_time_file(:)
    logical,       allocatable :: ig_time(:)
    real(8),       allocatable :: ig_properties(:)
    type(species_t)            :: ig_species
    ! Dispersed particles: one slot per dispersed phase associated with the block (P4)
    type(dp_slot_t), allocatable :: dp(:)
    ! Solid phase
    integer                    :: sp_id=0
    integer                    :: sp_n=0
    character(32), allocatable :: sp_time_file(:)
    logical,       allocatable :: sp_time(:)
    real(8),       allocatable :: sp_properties(:)
  contains
    procedure, pass(self)      :: build
    procedure, pass(self)      :: build_inflow_outflow_ig
    procedure, pass(self)      :: build_inflow_outflow_dp
    procedure, pass(self)      :: dp_slot
    procedure, pass(self)      :: build_wall_fluid
    procedure, pass(self)      :: build_wall_solid
    procedure, pass(self)      :: build_connection
    procedure, pass(self)      :: build_connection_solid
    procedure, pass(self)      :: check_ablating_keys
    procedure, pass(self)      :: build_periodic
    procedure, pass(self)      :: build_manifold
    procedure, pass(self)      :: build_gsi_ig
    procedure, pass(self)      :: build_special_dp
    procedure, pass(self)      :: correct_grain_flux
    procedure, pass(self)      :: mix_dp_inlets

  end type bc_t

  interface
    module subroutine build_inflow_outflow_ig(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(inout) :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_inflow_outflow_dp(self, k, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      integer,              intent(in)    :: k
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_wall_fluid(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(inout) :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_wall_solid(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_connection(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    !> Connection of a solid phase with ablating = T: the request for the coupled ablating wall 307 (FUSS),
    !> written where the connection pass makes the cell the FUSS side of a FUSS-MOSE 103 interface
    module subroutine build_connection_solid(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    !> The keys of the FUSS ablating wall (ablating, lambda, Tinf, bprime-file, env-file) are read on a wall
    !> (BC 306) or a connection (BC 307) of a solid phase only: refused on any other face
    module subroutine check_ablating_keys(self, sourceini, section, phase)
      class(bc_t),          intent(in)    :: self
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_periodic(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_manifold(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    module subroutine build_gsi_ig(self, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      type(file_ini),       intent(inout) :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    !> A face of the 500 family (manifold, gsi) seen by one dispersed phase, in its slot k: a symmetry,
    !> or an inlet on a solid-propellant grain that gives the phase's inlet keys (builder_500)
    module subroutine build_special_dp(self, k, sourceini, section, phase)
      class(bc_t),          intent(inout) :: self
      integer,              intent(in)    :: k
      type(file_ini),       intent(in)    :: sourceini
      character(len=*),     intent(in)    :: section
      type(phase_t),        intent(in)    :: phase
    end subroutine

    !> The gas flow of a solid-propellant grain that injects dispersed phases, once every phase of the block
    !> is built on the cell (builder_500)
    module subroutine correct_grain_flux(self)
      class(bc_t),          intent(inout) :: self
    end subroutine

    !> The mixture rule of the 401 inlet across the dispersed phases of the cell, once every phase of the block is
    !> built on it (builder_400dp)
    module subroutine mix_dp_inlets(self)
      class(bc_t),          intent(inout) :: self
    end subroutine

    !> The x,y (pure-2D) deck format is read by Q2D only: a BC that Q2D does not implement (408, 410
    !> inlets; 501 manifold) is refused at build time, naming the solver and the alternative (advice)
    module subroutine refuse_on_2d_mesh(self, id, what, advice)
      class(bc_t),          intent(in)    :: self
      integer,              intent(in)    :: id
      character(len=*),     intent(in)    :: what
      character(len=*),     intent(in)    :: advice
    end subroutine

    !> The record of an inlet carries a zero turbulence band under a model: a WARNING, for the inlets 401-404
    !> (builder_400ig) and the solid-propellant grain applied as an inlet (502, grain-wall = F, builder_500).
    !> bc_kind: the type the message names after the section
    module subroutine warn_turbulence_zero(self, bc_kind, what, model, keys)
      class(bc_t),          intent(in)    :: self
      character(len=*),     intent(in)    :: bc_kind
      character(len=*),     intent(in)    :: what
      character(len=*),     intent(in)    :: model
      character(len=*),     intent(in)    :: keys
    end subroutine

  end interface

  type, public:: obj_bc_cell_properties
    real(8), dimension(:,:), allocatable:: chimerainfo
  end type obj_bc_cell_properties


contains


  subroutine build(self,sourceini,section,phase)
    use grid_mod, only: mesh_cfg
    use finer,    only: file_ini
    implicit none
    class(bc_t),          intent(inout) :: self
    type(phase_t),        intent(in)    :: phase
    type(file_ini),       intent(inout) :: sourceini
    character(len=*),     intent(in)    :: section
    integer                             :: k

    ! Further initialization
    if (mesh_cfg%meshType==-1) then
      self % ci_n = 3
    elseif (mesh_cfg%meshType==-2) then
      self % ci_n = 4
    else
      self % ci_n = 5
    endif
    if (.not.allocated(self % ci_properties)) then
      allocate(self % ci_properties(1:self % ci_n))
    end if
    self % ci_properties = 0

    ! The FUSS ablating wall keys: refused here on any face but a wall or a connection of a solid phase,
    ! where the dispatch below would ignore them
    call check_ablating_keys(self, sourceini, section, phase)

    ! General BC properties (independent of phase type) are assigned first, based on the definition string. 
    select case(trim(self % definition))
    case(trim(MARKER_NULL))
      self % gp_id = 0
      return

    case(trim(MARKER_CONN), trim(MARKER_CHIM))
      self % gp_id = 100
      ! Fluid phases only: the roughness ends up on the 103 records (connection) and on
      ! the 104 records (chimera with the other phase) of their bc file
      if (phase % type=='IG' .or. phase % type=='RF') &
        call build_connection(self, sourceini, section, phase)
      ! Solid phase: ablating = T asks for the coupled ablating wall 307 (check_coupled_ablating, after the
      ! connection pass, refuses the cells that do not become the FUSS side of a FUSS-MOSE 103 interface)
      if (phase % type=='SP') call build_connection_solid(self, sourceini, section, phase)
      return

    case(trim(MARKER_AXIS))
      self % gp_id = 200
      ! [<face>] <phase>-type = outlet | symmetry : that dispersed phase gets 400 | 300 on the axis
      if (phase % type == 'DP') call dispersed_axis_override(self, sourceini, section, phase)
      return

    case(trim(MARKER_SYM))
      self % gp_id = 300
      return

    case(trim(MARKER_EXTRA))
      self % gp_id = 400
      return

    case(trim(MARKER_PER))
      call build_periodic(self, sourceini, section, phase)
      return

    case(trim(MARKER_MANIFOLD))
      ! A dispersed phase does not follow a manifold: a symmetry in its own slot (write_dp_bc prints the slot's
      ! id where the fluid's file keeps 501). The fluid's record is built by the fluid phase alone: built
      ! again for a dispersed phase of the block, its allocation stopped BCB.
      if (phase % type == 'DP') then
        k = self % dp_slot(phase % name)
        call build_special_dp(self, k, sourceini, section, phase)
      else
        call build_manifold(self, sourceini, section, phase)
      endif
      return

     ! case default
     !   write(*,*) '[ERROR] BC definition ', trim(self % definition), ' not implemented'
     !   stop

    end select


    ! Phase-specific properties
    select case(phase % type)

    ! Ideal-gas and real-fluid phases
    case('IG', 'RF')

      select case(trim(self % definition))
      case(trim(MARKER_WALL))
        call build_wall_fluid(self, sourceini, section, phase)

      case(trim(MARKER_INLET), trim(MARKER_OUTLET))
        call build_inflow_outflow_ig(self, sourceini, section, phase)

      case(trim(MARKER_GSI))
        call build_gsi_ig(self, sourceini, section, phase)

      ! case default
      !   write(*,*) '[ERROR] BC definition ', trim(self % definition), ' not implemented for ideal gas or real fluid phase'
      !   stop

      end select


    ! Dispersed phase
    case('DP')

      k = self % dp_slot(phase % name)

      select case(trim(self % definition))
      case(trim(MARKER_SYM))
        self % dp(k) % id = 300
        self % dp(k) % n = 0

      case (trim(MARKER_WALL))
        self % dp(k) % id = 301
        self % dp(k) % n = 0

      case (trim(MARKER_INLET), trim(MARKER_OUTLET))
        call build_inflow_outflow_dp(self, k, sourceini, section, phase)

      case (trim(MARKER_GSI))
        call build_special_dp(self, k, sourceini, section, phase)

      ! case default
      !   write(*,*) '[ERROR] BC definition ', trim(self % definition), ' not implemented for dispersed phase'
      !   stop

      end select


    ! Solid phase
    case('SP')

      select case(trim(self % definition))
      case(trim(MARKER_wall))
        call build_wall_solid(self, sourceini, section, phase)

      ! case default
      !   write(*,*) '[ERROR] BC definition ', trim(self % definition), ' not implemented for solid phase'
      !   stop
      
      end select


    case default
      write(*,*) '[ERROR] Phase type ', trim(phase % type), ' not supported'
      stop 1
  
    end select

  end subroutine build


  !> Index of the slot holding `phase_name` in self % dp, appending an empty one when
  !> absent. Exact name match, never substring. Every dispersed phase built on a
  !> face/cell therefore keeps its own id and payload arrays.
  function dp_slot(self, phase_name) result(k)
    implicit none
    class(bc_t),      intent(inout) :: self
    character(len=*), intent(in)    :: phase_name
    integer                         :: k
    type(dp_slot_t), allocatable    :: tmp(:)

    if (.not. allocated(self % dp)) allocate(self % dp(0))
    do k = 1, size(self % dp)
      if (trim(self % dp(k) % phase_name) == trim(phase_name)) return
    enddo
    allocate(tmp(1:size(self % dp)+1))
    tmp(1:size(self % dp)) = self % dp
    call move_alloc(tmp, self % dp)
    k = size(self % dp)
    self % dp(k) % phase_name = phase_name
  end function dp_slot


  !> Dispersed-phase override on an axisymmetric face:
  !>   [<face>]  type = axisymmetric  +  <phase>-type = outlet | symmetry
  !> outlet: the phase leaves through the axis (400); symmetry: the phase is mirrored at
  !> the axis (300, what an Eulerian phase wants). The gas keeps 200 either way. The
  !> auto-tagged wedge faces of a 2Daxi mesh carry no section, so the key is absent
  !> there and they keep 200.
  subroutine dispersed_axis_override(self, sourceini, section, phase)
    implicit none
    class(bc_t),          intent(inout) :: self
    type(file_ini),       intent(in)    :: sourceini
    character(len=*),     intent(in)    :: section
    type(phase_t),        intent(in)    :: phase
    character(len=64)                   :: w
    integer                             :: error, k

    if (len_trim(phase % name) == 0) return
    w = ''
    call sourceini%get(section_name=section, option_name=trim(phase % name)//'-type', val=w, error=error)
    if (error /= 0) return
    k = self % dp_slot(phase % name)
    select case (trim(adjustl(w)))
    case ('outlet')
      self % dp(k) % id = 400
      self % dp(k) % n  = 0
    case ('symmetry')
      self % dp(k) % id = 300
      self % dp(k) % n  = 0
    case default
      write(*,'(A)') '[ERROR] '//trim(phase % name)//'-type = '//trim(adjustl(w))// &
                     ': only "outlet" or "symmetry" is allowed for a dispersed phase on an axisymmetric face'
      stop 1
    end select
  end subroutine dispersed_axis_override

  ! subroutine MOSKA_connection(self, sourceini, section)
  !   use finer, only: file_ini
  !   implicit none
  !   class(obj_bc_cellface_properties), intent(inout) :: self
  !   type(file_ini), intent(in) :: sourceini
  !   character(len=*), intent(in) :: section
  !   integer :: error

  !   ! Assegno come prima info di stampa l'iniettore a cui sono connesso, se la condizione al contorno è girata dal 2D o dal 3D
  !   call sourceini%get(section_name=section, option_name='id_inj', val=self%properties(1), error=error)
  !   call sourceini%get(section_name=section, option_name='face_inj', val=self%properties(2), error=error)

  ! end subroutine MOSKA_connection

end module bc_mod
